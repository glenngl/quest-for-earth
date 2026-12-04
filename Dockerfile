FROM python:3.12-slim

LABEL org.opencontainers.image.title="Quest for Earth"
LABEL org.opencontainers.image.description="A browser multiplayer space-scavenger RPG: the bugs took the solar system; live off what you kill, steal or scavenge"
LABEL org.opencontainers.image.source="https://github.com/glenngl/quest-for-earth"

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    HOST=0.0.0.0

WORKDIR /app
COPY pyproject.toml README.md ./
COPY src ./src
RUN pip install --no-cache-dir . \
    && useradd --create-home --shell /usr/sbin/nologin appuser \
    && mkdir -p /data \
    && chown -R appuser:appuser /data

# The slim base image lags behind security patches, so upgrade the system
# libraries to keep the Trivy HIGH/CRITICAL gate green.
#
# This layer is LAST on purpose, and its cache key is forced to change on
# every build (CACHE_BUST is the CI run number). Caching it on the base
# image digest alone is not enough: the digest does not move when Debian
# publishes a security update, so the GHA cache happily restored a layer
# built against openssl 3.5.9-1~deb13u1 and shipped
# CVE-2026-107494 / CVE-2026-124709 (HIGH) to the registry. Keeping the
# layer last means busting it re-runs only this step; the pip and COPY
# layers stay cached.
ARG CACHE_BUST=0
RUN echo "cache-bust=${CACHE_BUST}" \
    && apt-get update \
    && apt-get -y --no-install-recommends upgrade \
    && rm -rf /var/lib/apt/lists/*

USER appuser

EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3)"

CMD ["quest-for-earth"]
