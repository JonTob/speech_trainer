import pytest
from fastapi.testclient import TestClient

from app.main import app, create_app
from app.settings import Settings
from app.topics import TOPICS

client = TestClient(app)


def test_health_endpoint() -> None:
    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_topics_are_listed() -> None:
    response = client.get("/api/v1/topics")

    assert response.status_code == 200
    assert response.json() == [topic.model_dump() for topic in TOPICS]


def test_security_headers_are_set() -> None:
    response = client.get("/health")

    assert response.headers["x-content-type-options"] == "nosniff"
    assert response.headers["x-frame-options"] == "DENY"
    assert response.headers["referrer-policy"] == "no-referrer"
    assert response.headers["cache-control"] == "no-store"


def test_production_hides_interactive_api_docs_and_rejects_untrusted_hosts() -> None:
    production_app = create_app(
        Settings(
            environment="production",
            allowed_hosts=("api.example.com",),
            cors_origins=("https://example.com",),
        )
    )
    production_client = TestClient(
        production_app,
        base_url="http://api.example.com",
    )

    assert production_client.get("/docs").status_code == 404
    assert production_client.get("/openapi.json").status_code == 404
    assert (
        production_client.get("/health", headers={"host": "evil.example"}).status_code
        == 400
    )
    assert (
        production_client.get(
            "/health", headers={"host": "api.example.com"}
        ).status_code
        == 200
    )


def test_production_accepts_loopback_health_checks() -> None:
    production_app = create_app(
        Settings(
            environment="production",
            allowed_hosts=("api.example.com",),
            cors_origins=(),
        )
    )
    response = TestClient(production_app, base_url="http://127.0.0.1:8000").get(
        "/health"
    )

    assert response.status_code == 200


def test_production_cors_is_limited_to_explicit_origins() -> None:
    production_app = create_app(
        Settings(
            environment="production",
            allowed_hosts=("api.example.com",),
            cors_origins=("https://example.com",),
        )
    )
    response = TestClient(production_app).get(
        "/api/v1/topics",
        headers={"host": "api.example.com", "origin": "https://attacker.example"},
    )

    assert response.status_code == 200
    assert "access-control-allow-origin" not in response.headers


def test_production_cors_allows_only_the_configured_https_origin() -> None:
    production_app = create_app(
        Settings(
            environment="production",
            allowed_hosts=("api.example.com",),
            cors_origins=("https://example.com",),
        )
    )
    response = TestClient(production_app).options(
        "/api/v1/topics",
        headers={
            "host": "api.example.com",
            "origin": "https://example.com",
            "access-control-request-method": "GET",
        },
    )

    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == "https://example.com"


@pytest.mark.parametrize(
    ("hosts", "origins"),
    [
        (("*",), ()),
        (("*.example.com",), ()),
        (("api.example.com",), ("*",)),
        (("api.example.com",), ("https://*.example.com",)),
        (("api.example.com",), ("http://example.com",)),
        (("api.example.com",), ("https://example.com/",)),
        ((), ()),
    ],
)
def test_production_settings_reject_wildcard_or_missing_allowlists(
    hosts: tuple[str, ...], origins: tuple[str, ...]
) -> None:
    with pytest.raises(ValueError):
        Settings(environment="production", allowed_hosts=hosts, cors_origins=origins)
