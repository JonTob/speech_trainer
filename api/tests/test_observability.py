import json
import logging
from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.observability import JsonFormatter, anonymized_client
from app.settings import Settings


class _ListHandler(logging.Handler):
    def __init__(self) -> None:
        super().__init__()
        self.setFormatter(JsonFormatter())
        self.lines: list[str] = []

    def emit(self, record: logging.LogRecord) -> None:
        self.lines.append(self.format(record))


@pytest.fixture
def log() -> Iterator[_ListHandler]:
    handler = _ListHandler()
    logger = logging.getLogger("app")
    logger.addHandler(handler)
    yield handler
    logger.removeHandler(handler)


@pytest.fixture
def client() -> TestClient:
    application = create_app(
        Settings(environment="test", allowed_hosts=("testserver",), cors_origins=())
    )

    @application.get("/boom")
    def boom() -> None:
        raise RuntimeError("geheimer Inhalt")

    return TestClient(application)


def test_request_is_logged_with_matching_id_and_no_personal_data(
    client: TestClient, log: _ListHandler
) -> None:
    response = client.get(
        "/api/v1/topics?category=privat",
        headers={
            "x-forwarded-for": "1.2.3.4, 203.0.113.77",
            "x-request-id": "forged",
            "user-agent": "Dart/3.7 (dart:io)",
        },
    )

    assert len(log.lines) == 1
    entry = json.loads(log.lines[0])
    assert entry["request_id"] == response.headers["x-request-id"] != "forged"
    assert (entry["method"], entry["path"], entry["status"]) == (
        "GET",
        "/api/v1/topics",
        200,
    )
    assert entry["client"] == "203.0.113.0/24"
    assert entry["user_agent"] == "Dart/3.7 (dart:io)"
    assert entry["duration_ms"] >= 0
    assert "203.0.113.77" not in log.lines[0]
    assert "privat" not in log.lines[0]


def test_unhandled_errors_are_traceable_without_leaking_details(
    client: TestClient, log: _ListHandler
) -> None:
    response = client.get("/boom")

    assert response.status_code == 500
    assert response.json() == {"detail": "Internal Server Error"}
    assert response.headers["x-content-type-options"] == "nosniff"
    error, request = (json.loads(line) for line in log.lines)
    assert error["error"] == "RuntimeError"
    assert any("boom" in frame for frame in error["trace"])
    assert request["status"] == 500
    assert (
        error["request_id"] == request["request_id"] == response.headers["x-request-id"]
    )
    assert "geheimer Inhalt" not in "".join(log.lines)


def test_only_successful_health_checks_are_not_logged(
    client: TestClient, log: _ListHandler
) -> None:
    client.get("/health")
    assert log.lines == []

    rejected = client.get("/health", headers={"host": "evil.example"})
    assert rejected.headers["x-request-id"]
    assert json.loads(log.lines[0])["status"] == 400


@pytest.mark.parametrize(
    ("forwarded", "expected"),
    [
        (b"2001:db8:1:2:3::4", "2001:db8:1::/48"),
        (b"not-an-ip", None),
        (b"", "198.51.100.0/24"),
    ],
)
def test_client_addresses_are_shortened(forwarded: bytes, expected: str | None) -> None:
    scope = {
        "type": "http",
        "client": ("198.51.100.9", 1234),
        "headers": [(b"x-forwarded-for", forwarded)],
    }

    assert anonymized_client(scope) == expected


@pytest.mark.parametrize(
    ("value", "expected"),
    [
        ("76501C561501aebfa5502f32", "76501c561501"),
        ("<script>", "unknown"),
        ("", "unknown"),
    ],
)
def test_commit_comes_from_the_environment(
    monkeypatch: pytest.MonkeyPatch, value: str, expected: str
) -> None:
    monkeypatch.setenv("APP_ENV", "test")
    monkeypatch.setenv("APP_COMMIT", value)

    assert Settings.from_environment().commit == expected
