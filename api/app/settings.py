import os
import re
from dataclasses import dataclass
from urllib.parse import urlsplit


def _csv_environment(name: str) -> tuple[str, ...]:
    value = os.environ.get(name, "")
    return tuple(item.strip() for item in value.split(",") if item.strip())


@dataclass(frozen=True, slots=True)
class Settings:
    environment: str
    allowed_hosts: tuple[str, ...]
    cors_origins: tuple[str, ...]
    commit: str = "unknown"

    def __post_init__(self) -> None:
        if self.environment not in {"development", "production", "test"}:
            raise ValueError("APP_ENV must be development, test, or production")
        if self.is_production:
            if not self.allowed_hosts or any(
                "*" in host for host in self.allowed_hosts
            ):
                raise ValueError(
                    "Production requires explicit ALLOWED_HOSTS without wildcards"
                )
            for origin in self.cors_origins:
                parsed_origin = urlsplit(origin)
                if (
                    "*" in origin
                    or parsed_origin.scheme != "https"
                    or not parsed_origin.netloc
                    or parsed_origin.path
                    or parsed_origin.query
                    or parsed_origin.fragment
                ):
                    raise ValueError(
                        "Production CORS_ORIGINS must list exact HTTPS origins"
                    )

    @property
    def is_production(self) -> bool:
        return self.environment == "production"

    @classmethod
    def from_environment(cls) -> "Settings":
        environment = os.environ.get("APP_ENV", "development").strip().lower()
        hosts = _csv_environment("ALLOWED_HOSTS")
        origins = _csv_environment("CORS_ORIGINS")
        if environment != "production" and not hosts:
            hosts = ("localhost", "127.0.0.1", "testserver")

        commit = os.environ.get("APP_COMMIT", "").strip().lower()
        if not re.fullmatch(r"[0-9a-f]{7,40}", commit):
            commit = "unknown"

        return cls(
            environment=environment,
            allowed_hosts=hosts,
            cors_origins=origins,
            commit=commit[:12],
        )
