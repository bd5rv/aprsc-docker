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
RUN apk add --no-cache \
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
    perl

# Clone aprsc source code from GitHub
WORKDIR /tmp
RUN git clone https://github.com/hessu/aprsc.git aprsc && \
    cd /tmp/aprsc && git checkout "${APRSC_REF}"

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

# Install runtime dependencies
RUN apk add --no-cache \
    libevent \
    libssl3 \
    libcrypto3 \
    lksctp-tools \
    libcap \
    protobuf-c \
    tini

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
