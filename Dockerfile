# The server, without installing Agentica: docker compose up -d (see compose.yaml).
# AGENTICA_VERSION is the version of agentica.toml (also pinned in the CI), with the SHA-256 of its two Linux archives
# (the SHA256SUMS of the release): change them together.

ARG DEBIAN_IMAGE=debian:trixie-20261123-slim

FROM ${DEBIAN_IMAGE} AS build
ARG AGENTICA_VERSION=0.45.2
ARG AGENTICA_SHA256_AMD64=555c458f50780e3edbec2b52cd1f12d37e143191dbca2e8f145d75db4d0b322a
ARG AGENTICA_SHA256_ARM64=27971c89867f2f96aaffee082aa99a27ac944dcf61eaa93e8134d3901de7ecf5
ARG TARGETARCH

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git gcc libc6-dev make libsqlite3-0 \
    && rm -rf /var/lib/apt/lists/*

# The release archive, checked against the hash pinned here and against the SHA256SUMS of the release: a mismatch of
# either fails the build.
RUN set -eu; \
    case "${TARGETARCH}" in \
      amd64) platform=linux-x86_64; sha256="${AGENTICA_SHA256_AMD64}" ;; \
      arm64) platform=linux-arm64; sha256="${AGENTICA_SHA256_ARM64}" ;; \
      *) echo "no Agentica release for ${TARGETARCH}" >&2; exit 1 ;; esac; \
    archive="agentica-${AGENTICA_VERSION}-${platform}.tar.gz"; \
    base="https://github.com/agentica-lang/agentica/releases/download/${AGENTICA_VERSION}"; \
    cd /tmp; \
    curl -fsSL -o "${archive}" "${base}/${archive}"; \
    curl -fsSL -o SHA256SUMS "${base}/SHA256SUMS"; \
    echo "${sha256}  ${archive}" | sha256sum -c -; \
    grep -F "  ${archive}" SHA256SUMS | sha256sum -c -; \
    mkdir /opt/agentica; \
    tar -xzf "${archive}" --strip-components=1 -C /opt/agentica; \
    rm -f "${archive}" SHA256SUMS

# Agentica names a built native module by the path of the C compiler (CC) and the first lines of `cc --version` and
# `cc -dumpmachine`. The runtime stage has no compiler, so it gets a stub at the same path that gives the same two
# answers and fails every other call: the module is found in the cache even when the program is compiled again.
RUN printf '#!/bin/sh\nexec gcc "$@"\n' > /usr/local/bin/cc-agentica \
    && chmod 0755 /usr/local/bin/cc-agentica \
    && mkdir -p /opt/cc-stub/share \
    && gcc --version | head -n 1 > /opt/cc-stub/share/version \
    && gcc -dumpmachine > /opt/cc-stub/share/machine \
    && printf '#!/bin/sh\ncase "$1" in\n  --version) cat /usr/local/share/cc-stub/version ;;\n  -dumpmachine) cat /usr/local/share/cc-stub/machine ;;\n  *) echo "no C compiler in this image" >&2; exit 1 ;;\nesac\n' > /opt/cc-stub/cc-agentica \
    && chmod 0755 /opt/cc-stub/cc-agentica

RUN useradd --system --uid 10001 --create-home cube \
    && mkdir /app /opt/cache \
    && chown cube:cube /app /opt/cache

ENV PATH=/opt/agentica/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    HOME=/home/cube \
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
    && useradd --system --uid 10001 --create-home cube \
    && mkdir /app /data \
    && chown cube:cube /app /data

COPY --from=build /opt/agentica /opt/agentica
COPY --from=build /opt/cc-stub/cc-agentica /usr/local/bin/cc-agentica
COPY --from=build /opt/cc-stub/share /usr/local/share/cc-stub
COPY --from=build --chown=cube:cube /opt/cache /opt/cache
COPY --from=build --chown=cube:cube /app /app

ENV PATH=/opt/agentica/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    HOME=/home/cube \
    CC=/usr/local/bin/cc-agentica \
    XDG_CACHE_HOME=/opt/cache

USER cube
WORKDIR /app
VOLUME /data
EXPOSE 25565

# The options of the server go after it: docker run IMAGE --name "My world" --generator classic
ENTRYPOINT ["agentica", "main.agc", "--host", "0.0.0.0", "--world", "/data/world.db"]

# Looks for a socket listening on port 25565 (63DD in hex) in the IPv4 table, with no connection: a connection that
# sends nothing is a line of the log. It assumes the IPv4 bind of the entrypoint; with another --host (IPv6) or --port,
# build the image with this line changed.
HEALTHCHECK --interval=30s --timeout=3s --start-period=20s --retries=3 \
    CMD ["grep", "-q", ":63DD 00000000:0000 0A", "/proc/net/tcp"]
