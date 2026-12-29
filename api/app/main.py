import logging

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from starlette.middleware.trustedhost import TrustedHostMiddleware

from app.observability import RequestContextMiddleware, configure_logging
from app.settings import Settings
from app.topics import router as topics_router


def create_app(settings: Settings | None = None) -> FastAPI:
    configuration = settings or Settings.from_environment()
    docs_enabled = not configuration.is_production
    application = FastAPI(
        title="Sprechraum API",
        summary="API für kurze Kommunikationsübungen",
        version="0.1.0",
        docs_url="/docs" if docs_enabled else None,
        redoc_url=None,
        openapi_url="/openapi.json" if docs_enabled else None,
    )

    application.add_middleware(
        TrustedHostMiddleware,
        # Loopback stays allowed so health checks on the server itself succeed.
        allowed_hosts=[*configuration.allowed_hosts, "127.0.0.1"],
    )
    if configuration.cors_origins:
        application.add_middleware(
            CORSMiddleware,
            allow_origins=list(configuration.cors_origins),
        )

    # Added last so it is outermost and also covers rejected requests.
    application.add_middleware(RequestContextMiddleware)

    application.include_router(topics_router, prefix="/api/v1")

    @application.get("/health", tags=["health"])
    def health_check() -> dict[str, str]:
        return {"status": "ok"}

    return application


configure_logging()
_settings = Settings.from_environment()
# Logged rather than exposed by /health, which is public.
logging.getLogger("app").info(
    "starting",
    extra={
        "fields": {"commit": _settings.commit, "environment": _settings.environment}
    },
)
app = create_app(_settings)
