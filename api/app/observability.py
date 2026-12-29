"""Request IDs, security headers and JSON logs without personal data."""

import json
import logging
import sys
import traceback
from datetime import UTC, datetime
from ipaddress import ip_address, ip_network
from time import perf_counter
from uuid import uuid4

from starlette.datastructures import Headers, MutableHeaders
from starlette.responses import JSONResponse
from starlette.types import ASGIApp, Message, Receive, Scope, Send

logger = logging.getLogger("app.requests")

_SECURITY_HEADERS = {
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "DENY",
    "Referrer-Policy": "no-referrer",
    "Cache-Control": "no-store",
}


class JsonFormatter(logging.Formatter):
    """One JSON object per line.

    Exception messages can contain user input, so only the exception type and
    the code locations are logged.
    """

    def format(self, record: logging.LogRecord) -> str:
        entry: dict[str, object] = {
            "time": datetime.fromtimestamp(record.created, UTC).isoformat(
                timespec="milliseconds"
            ),
            "level": record.levelname.lower(),
            "message": record.getMessage(),
        }
        entry.update(getattr(record, "fields", {}))
        if record.exc_info and record.exc_info[0]:
            entry["error"] = record.exc_info[0].__name__
            entry["trace"] = [
                f"{frame.filename}:{frame.lineno} {frame.name}"
                for frame in traceback.extract_tb(record.exc_info[2])
            ]
        return json.dumps(entry)


def configure_logging() -> None:
    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(JsonFormatter())
    for name in ("app", "uvicorn"):
        target = logging.getLogger(name)
        target.handlers = [handler]
        target.setLevel(logging.INFO)
        target.propagate = False


def anonymized_client(scope: Scope) -> str | None:
    """Return the client network (/24 or /48), never the full address.

    The API is only reachable through the local reverse proxy, which appends
    the real peer as the last X-Forwarded-For entry.
    """
    forwarded = Headers(scope=scope).get("x-forwarded-for", "")
    peer = scope.get("client")
    candidate = forwarded.rpartition(",")[2].strip() or (peer[0] if peer else "")
    try:
        address = ip_address(candidate)
    except ValueError:
        return None
    prefix = 24 if address.version == 4 else 48
    return str(ip_network((address.packed, prefix), strict=False))


class RequestContextMiddleware:
    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        # Always generated here: a client-supplied ID could forge log entries.
        request_id = uuid4().hex
        started = perf_counter()
        status: int | None = None

        async def send_with_headers(message: Message) -> None:
            nonlocal status
            if message["type"] == "http.response.start":
                status = message["status"]
                headers = MutableHeaders(scope=message)
                headers.update(_SECURITY_HEADERS)
                headers["X-Request-ID"] = request_id
            await send(message)

        try:
            await self.app(scope, receive, send_with_headers)
        except Exception:
            logger.exception(
                "unhandled error", extra={"fields": {"request_id": request_id}}
            )
            if status is not None:
                raise
            response = JSONResponse({"detail": "Internal Server Error"}, 500)
            await response(scope, receive, send_with_headers)
        finally:
            # Successful health checks run every 30 seconds and would only add noise.
            if scope["path"] != "/health" or status != 200:
                logger.info(
                    "request",
                    extra={
                        "fields": {
                            "request_id": request_id,
                            "method": scope["method"],
                            "path": scope["path"][:200],
                            "status": status,
                            "duration_ms": round((perf_counter() - started) * 1000, 1),
                            "client": anonymized_client(scope),
                            "user_agent": Headers(scope=scope).get("user-agent", "")[
                                :100
                            ],
                        }
                    },
                )
