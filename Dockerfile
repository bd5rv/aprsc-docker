# ============================================================
# Stage 1: Build stage (based on Alpine Linux)
# ============================================================
FROM alpine:latest AS builder

# Platform build arguments (automatically set by buildx)
ARG TARGETPLATFORM
ARG BUILDPLATFORM
ARG TARGETARCH

# Upstream aprsc source revision (branch, tag or commit SHA)
ARG APRSC_REF=main

# Display build information for debugging
RUN echo "Building on $BUILDPLATFORM for $TARGETPLATFORM (arch: $TARGETARCH)"

# Install build dependencies
# (the package repositories are slow and occasionally drop a connection, so
# retry before failing the whole build)
RUN set -eux; \
    for i in 1 2 3; do \
        apk add --no-cache \
            build-base \
            gcc \
            make \
            git \
            ca-certificates \
            libevent-dev \
            openssl-dev \
            lksctp-tools-dev \
            libcap-dev \
            protobuf-c-dev \
            protobuf-c-compiler \
            perl && break; \
        echo "apk add attempt $i failed, retrying" >&2; \
        sleep 10; \
    done

# Fetch the aprsc source revision we build.
#
# A plain "git clone" of the whole history is both slow and fragile on our
# runners (HTTP/2 transfers get reset mid-transfer: "curl 92 ... stream not
# closed cleanly"). Fetch just the one commit with HTTP/1.1 and retry.
#
# aprsc derives its version string from "git describe" as "g<short sha>",
# which needs tags and history. A one-commit fetch has neither, so record the
# same value in src/GITVERSION (the file src/Makefile.in falls back to when
# .git is absent) and drop .git. Result: "3.0.2-g50353cb", identical to a
# full clone.
WORKDIR /tmp
RUN set -eux; \
    git init -q aprsc; \
    cd aprsc; \
    git remote add origin https://github.com/hessu/aprsc.git; \
    attempts=0; \
    until git -c http.version=HTTP/1.1 fetch --depth 1 origin "${APRSC_REF}"; do \
        attempts=$((attempts + 1)); \
        if [ "$attempts" -ge 5 ]; then \
            echo "git fetch of ${APRSC_REF} failed after $attempts attempts" >&2; \
            exit 1; \
        fi; \
        echo "git fetch attempt $attempts failed, retrying" >&2; \
        sleep $((attempts * 10)); \
    done; \
    git -c advice.detachedHead=false checkout -q FETCH_HEAD; \
    printf 'g%s\n' "$(git rev-parse --short=7 HEAD)" > src/GITVERSION; \
    rm -rf .git; \
    cat src/GITVERSION

# Compile and install
WORKDIR /tmp/aprsc/src
RUN ./configure \
        --prefix=/opt/aprsc \
        --sysconfdir=/etc/aprsc \
        --localstatedir=/var && \
    make && \
    make install DESTDIR=/tmp/aprsc-install

# ============================================================
# Stage 2: Runtime stage (based on Alpine Linux - minimal image)
# ============================================================
FROM alpine:latest

# Upstream revision this image was built from (same build arg as the builder
# stage). Stamped as a label so the CI can tell from Docker Hub whether the
# published image is still current - see .gitlab/scripts/detect-upstream.sh.
ARG APRSC_REF=main

LABEL org.opencontainers.image.title="aprsc-docker" \
      org.opencontainers.image.description="aprsc APRS-IS server with zero-configuration Docker entrypoint" \
      org.opencontainers.image.source="https://github.com/hessu/aprsc" \
      org.opencontainers.image.revision="${APRSC_REF}" \
      org.opencontainers.image.licenses="MIT"

# Install runtime dependencies (retry: the package mirror occasionally drops
# connections on our runners)
RUN set -eux; \
    for i in 1 2 3; do \
        apk add --no-cache \
            libevent \
            libssl3 \
            libcrypto3 \
            lksctp-tools \
            libcap \
            protobuf-c \
            tini && break; \
        echo "apk add attempt $i failed, retrying" >&2; \
        sleep 10; \
    done

# Copy compiled files from builder stage
COPY --from=builder /tmp/aprsc-install /

# Create aprsc user and group
RUN addgroup -S aprsc && \
    adduser -S -D -H -h /var/run/aprsc -s /sbin/nologin -G aprsc aprsc

# Copy example configuration file from builder stage
COPY --from=builder /tmp/aprsc/src/aprsc.conf /etc/aprsc/aprsc.conf.example

# Copy entrypoint script
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Create necessary directories and set permissions
RUN mkdir -p /var/run/aprsc /var/run/aprsc/logs /var/log/aprsc /etc/aprsc && \
    ln -s /opt/aprsc/web /var/run/aprsc/web && \
    chown -R aprsc:aprsc /var/run/aprsc /var/log/aprsc /etc/aprsc && \
    chmod 755 /var/run/aprsc /var/log/aprsc

# Expose ports (adjust according to your configuration)
# 14580: APRS-IS client port (TCP/UDP)
# 10152: APRS-IS full feed port (TCP/UDP)
# 8080: UDP packet submission + HTTP position upload
# 14501: HTTP status monitoring page
# 10153/14581: optional IS2 full feed / IS2 client ports (aprsc 3.x)
EXPOSE 14580 10152 8080 8080/udp 14501 10153 14581

# Set working directory
WORKDIR /var/run/aprsc

# Use tini and entrypoint script
ENTRYPOINT ["/sbin/tini", "--", "/usr/local/bin/entrypoint.sh"]

# Health check: Verify HTTP status page is responding
# The port follows APRSC_HTTP_STATUS_PORT (default 14501)
HEALTHCHECK --interval=30s --timeout=10s --retries=3 --start-period=40s \
    CMD sh -c 'wget --quiet --tries=1 --spider "http://127.0.0.1:${APRSC_HTTP_STATUS_PORT:-14501}/" || exit 1'

# Start aprsc
# Configuration will be auto-generated from environment variables if not provided
# -u aprsc: Run as aprsc user (secure)
CMD ["/opt/aprsc/sbin/aprsc", "-c", "/etc/aprsc/aprsc.conf", "-u", "aprsc"]
