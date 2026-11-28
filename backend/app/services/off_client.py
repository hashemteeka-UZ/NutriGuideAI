"""Open Food Facts product read API (v3.6), with the 15 reads/min/IP limit enforced here.

Only the fields the app needs are requested. A process-wide token bucket keeps this server
under the published limit; when it is empty the caller gets ProductLookupBusyError instead of
waiting. Tests replace the client through get_off_client.
"""

from __future__ import annotations

import threading
import time
from collections.abc import Callable
from functools import lru_cache
from typing import Any, Final, Protocol

import httpx

from app.core.config import Settings, get_settings

OFF_FIELDS: Final = (
    "product_name",
    "product_name_ar",
    "brands",
    "image_front_url",
    "serving_quantity",
    "nutrition",
    "allergens_tags",
    "nutriscore_grade",
    "categories_tags",
)
USER_AGENT_PREFIX: Final = "NutriGuideAI/1.3 (graduation project; contact "


class ProductLookupBusyError(Exception):
    """Our share of the Open Food Facts rate limit is used up for this minute."""


class ProductLookupUnavailableError(Exception):
    """Open Food Facts timed out or answered with an error."""


class TokenBucket:
    """`capacity` tokens refilled evenly over one minute; thread-safe."""

    def __init__(self, per_minute: int, clock: Callable[[], float] = time.monotonic) -> None:
        self._capacity = float(per_minute)
        self._tokens = float(per_minute)
        self._rate = per_minute / 60.0
        self._clock = clock
        self._updated = clock()
        self._lock = threading.Lock()

    def take(self) -> bool:
        with self._lock:
            now = self._clock()
            self._tokens = min(self._capacity, self._tokens + (now - self._updated) * self._rate)
            self._updated = now
            if self._tokens < 1:
                return False
            self._tokens -= 1
            return True


class OffClient(Protocol):
    def fetch(self, barcode: str) -> dict[str, Any] | None:
        """The `product` object, or None when Open Food Facts has no such product."""
        ...


class HttpOffClient:
    def __init__(self, settings: Settings, bucket: TokenBucket, http: httpx.Client) -> None:
        self._settings = settings
        self._bucket = bucket
        self._http = http

    def fetch(self, barcode: str) -> dict[str, Any] | None:
        if not self._bucket.take():
            raise ProductLookupBusyError("Open Food Facts read limit reached; retry in a minute")
        settings = self._settings
        url = f"{settings.OFF_BASE_URL}/api/{settings.OFF_API_VERSION}/product/{barcode}.json"
        try:
            response = self._http.get(
                url,
                params={"fields": ",".join(OFF_FIELDS)},
                headers={"User-Agent": f"{USER_AGENT_PREFIX}{settings.OFF_CONTACT})"},
                timeout=settings.OFF_TIMEOUT_SECONDS,
            )
        except httpx.HTTPError as exc:
            raise ProductLookupUnavailableError(f"Open Food Facts: {type(exc).__name__}") from exc
        if response.status_code == 404:
            return None
        if response.status_code != 200:
            raise ProductLookupUnavailableError(f"Open Food Facts HTTP {response.status_code}")
        try:
            body = response.json()
        except ValueError as exc:
            raise ProductLookupUnavailableError("Open Food Facts returned no JSON") from exc
        product = body.get("product") if isinstance(body, dict) else None
        if body.get("status") == "failure" or not isinstance(product, dict):
            return None
        return product


@lru_cache
def _default_client() -> HttpOffClient:
    settings = get_settings()
    return HttpOffClient(settings, TokenBucket(settings.OFF_READS_PER_MINUTE), httpx.Client())


def get_off_client() -> OffClient:
    """FastAPI dependency; tests override it with recorded fixtures."""
    return _default_client()
