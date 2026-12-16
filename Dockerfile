# The server, without installing Agentica: docker compose up -d (see compose.yaml).
# AGENTICA_VERSION is the version of agentica.toml (also pinned in the CI): change them together.

ARG DEBIAN_IMAGE=debian:trixie-20261123-slim

FROM ${DEBIAN_IMAGE} AS build
ARG AGENTICA_VERSION=0.45.2
ARG TARGETARCH

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git gcc libc6-dev make libsqlite3-0 \
    && rm -rf /var/lib/apt/lists/*

# The release archive, checked against the SHA256SUMS of the release: a mismatch fails the build.
RUN set -eu; \
    case "${TARGETARCH}" in amd64) platform=linux-x86_64 ;; arm64) platform=linux-arm64 ;; \
      *) echo "no Agentica release for ${TARGETARCH}" >&2; exit 1 ;; esac; \
    archive="agentica-${AGENTICA_VERSION}-${platform}.tar.gz"; \
    base="https://github.com/agentica-lang/agentica/releases/download/${AGENTICA_VERSION}"; \
    cd /tmp; \
    curl -fsSL -o "${archive}" "${base}/${archive}"; \
    curl -fsSL -o SHA256SUMS "${base}/SHA256SUMS"; \
    grep -F "  ${archive}" SHA256SUMS | sha256sum -c -; \
    mkdir /opt/agentica; \
    tar -xzf "${archive}" --strip-components=1 -C /opt/agentica; \
    rm -f "${archive}" SHA256SUMS

# Agentica keys a built native module by the path of its C compiler, so both stages use the same path: a wrapper of gcc
# here, and a stub in the runtime stage, which has no compiler and finds the module already built.
RUN printf '#!/bin/sh\nexec gcc "$@"\n' > /usr/local/bin/cc-agentica && chmod 0755 /usr/local/bin/cc-agentica

RUN useradd --system --uid 10001 --create-home cube \
    && mkdir /app /opt/cache \
    && chown cube:cube /app /opt/cache

ENV PATH=/opt/agentica/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    CC=/usr/local/bin/cc-agentica \
    XDG_CACHE_HOME=/opt/cache

USER cube
WORKDIR /app

# The packages of agentica.lock. The manifest names native/, so install needs it.
COPY --chown=cube:cube Makefile agentica.toml agentica.lock ./
COPY --chown=cube:cube native ./native
RUN make install

COPY --chown=cube:cube main.agc ./
COPY --chown=cube:cube src ./src

# Run the server once, so the program is compiled and native/ (the terrain, and the SQLite module of db) is built.
RUN set -eu; \
    agentica main.agc --port 0 --world :memory: --generator classic --seed 1 > /tmp/warm.log 2>&1 & pid=$!; \
    for _ in $(seq 180); do grep -q listening /tmp/warm.log && break; sleep 1; done; \
    kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; \
    cat /tmp/warm.log; grep -q listening /tmp/warm.log

FROM ${DEBIAN_IMAGE}

RUN apt-get update \
    && apt-get install -y --no-install-recommends libsqlite3-0 \
    && rm -rf /var/lib/apt/lists/* \
    && printf '#!/bin/sh\ncase "$1" in --version) echo "no C compiler in this image" ;; *) echo "no C compiler in this image" >&2; exit 1 ;; esac\n' \
        > /usr/local/bin/cc-agentica \
    && chmod 0755 /usr/local/bin/cc-agentica \
    && useradd --system --uid 10001 cube \
    && mkdir /data \
    && chown cube:cube /data

COPY --from=build /opt/agentica /opt/agentica
COPY --from=build --chown=cube:cube /opt/cache /opt/cache
COPY --from=build --chown=cube:cube /app /app

ENV PATH=/opt/agentica/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    CC=/usr/local/bin/cc-agentica \
    XDG_CACHE_HOME=/opt/cache

USER cube
WORKDIR /app
VOLUME /data
EXPOSE 25565

# The options of the server go after it: docker run IMAGE --name "My world" --generator classic
ENTRYPOINT ["agentica", "main.agc", "--host", "0.0.0.0", "--world", "/data/world.db"]

HEALTHCHECK --interval=30s --timeout=3s --start-period=20s --retries=3 \
    CMD ["bash", "-c", "exec 3<>/dev/tcp/127.0.0.1/25565"]
