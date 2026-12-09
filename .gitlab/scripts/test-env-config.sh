#!/bin/bash
# Validate the configuration that entrypoint.sh generates from environment
# variables against the aprsc binary that actually ships in the image.
#
# For each scenario the container is started with only the entrypoint (not the
# real aprsc start command), the generated /etc/aprsc/aprsc.conf is then
# parsed with "aprsc -c <file> -y" (try config, exit after parsing) and the
# exit status decides pass/fail. This catches misspelled directive names - the
# kind of bug that env coverage alone can not see.

set -e

IMAGE="${TEST_IMAGE:-${DOCKERHUB_IMAGE:-bd5rv/aprsc}:test}"
FAILED=0
RUN=0

echo "=========================================="
echo "Generated Configuration Validation"
echo "=========================================="
echo "Testing image: $IMAGE"
echo ""

# run_case <name> [VAR=value ...]
run_case() {
    name="$1"
    shift

    RUN=$((RUN + 1))
    echo "Case $RUN: $name"

    if docker run --rm --entrypoint sh "$@" "$IMAGE" -c '
            sh /usr/local/bin/entrypoint.sh true > /tmp/entrypoint.log 2>&1 || {
                echo "entrypoint failed:"; cat /tmp/entrypoint.log; exit 1; }
            cd /var/run/aprsc
            /opt/aprsc/sbin/aprsc -c /etc/aprsc/aprsc.conf -y -u aprsc
        ' > /tmp/case.log 2>&1
    then
        # "Failed to apply initial POSIX capabilities" is expected without
        # privileges and is not a configuration error.
        grep -v "POSIX capabilities" /tmp/case.log || true
        echo "  ok"
    else
        echo "  FAILED"
        grep -v "POSIX capabilities" /tmp/case.log || true
        FAILED=$((FAILED + 1))
    fi
    echo ""
}

# 1. Defaults only
run_case "defaults"

# 2. Minimal production style configuration
run_case "server identity + uplink" \
    -e APRSC_SERVER_ID=N0CALL \
    -e APRSC_PASSCODE=12345 \
    -e APRSC_MY_ADMIN="Test Operator, N0CALL" \
    -e APRSC_MY_EMAIL=ops@example.com \
    -e APRSC_UPLINK_ENABLED=yes

# 3. Every listener type, including the aprsc 3.x IS2 ports
run_case "all listener types" \
    -e APRSC_SERVER_ID=N0CALL \
    -e APRSC_PASSCODE=12345 \
    -e APRSC_ENABLE_FULL_FEED=yes \
    -e APRSC_ENABLE_IGATE=yes \
    -e APRSC_ENABLE_UDP_SUBMIT=yes \
    -e APRSC_ENABLE_IS2_FULL_FEED=yes \
    -e APRSC_ENABLE_IS2_IGATE=yes \
    -e APRSC_ENABLE_DUPE_FEED=yes \
    -e APRSC_ENABLE_IS2_DUPE_FEED=yes

# 4. Listener options
run_case "listener options" \
    -e APRSC_SERVER_ID=N0CALL \
    -e APRSC_PASSCODE=12345 \
    -e APRSC_LISTEN_ADDR=0.0.0.0 \
    -e APRSC_IGATE_FILTER='m/500' \
    -e APRSC_IGATE_MAX_CLIENTS=100 \
    -e APRSC_FULL_FEED_MAX_CLIENTS=25 \
    -e APRSC_FULL_FEED_HIDDEN=no \
    -e APRSC_NO_IS2_UPGRADE=yes \
    -e APRSC_IGATE_TLS_KEY=/etc/aprsc/tls/server.key \
    -e APRSC_IGATE_TLS_CERT=/etc/aprsc/tls/server.crt

# 5. Tuning and IS2/core directives
run_case "tuning and IS2 options" \
    -e APRSC_SERVER_ID=N0CALL \
    -e APRSC_PASSCODE=12345 \
    -e APRSC_WORKER_THREADS=4 \
    -e APRSC_STATS_INTERVAL=60 \
    -e APRSC_EXPIRY_INTERVAL=30 \
    -e APRSC_LAST_POSITION_CACHE=120 \
    -e APRSC_LOGIN_TIMEOUT=30s \
    -e APRSC_IBUF_SIZE=8192 \
    -e APRSC_OBUF_SIZE=8192 \
    -e APRSC_HTTP_MAX_CLIENTS=20 \
    -e APRSC_HTTP_STATUS_OPTIONS='public, max-age=60' \
    -e APRSC_UPSTREAM_TIMEOUT=30s \
    -e APRSC_CLIENT_TIMEOUT=24h \
    -e APRSC_PEERGROUP_KEY_TRANSMIT=2 \
    -e APRSC_Q_PROTOCOL_ID=Z \
    -e APRSC_DISALLOW_OTHER_Q_PROTOCOLS=yes \
    -e APRSC_DISALLOW_UNVERIFIED=yes \
    -e APRSC_IS2_RECEIVED=yes \
    -e APRSC_IS2_RECEIVED_ADDR=yes \
    -e APRSC_IS2_RECEIVED_AGE_DROP=yes \
    -e APRSC_QUIRKS_MODE=yes \
    -e APRSC_FAKE_VERSION='aprsc 2.1.21' \
    -e APRSC_DISALLOW_LOGIN_CALL='N0CALL* BAD1*' \
    -e APRSC_DISALLOW_SOURCE_CALL='BAD2*' \
    -e APRSC_DISALLOW_IGATE_CALL='BAD3*' \
    -e APRSC_PEERGROUP_KEY='1 s3cretkey'

# 6. IS2 uplink over SCTP with TLS
run_case "IS2 uplink" \
    -e APRSC_SERVER_ID=N0CALL \
    -e APRSC_PASSCODE=12345 \
    -e APRSC_UPLINK_ENABLED=yes \
    -e APRSC_UPLINK_IS2=yes \
    -e APRSC_UPLINK_PROTO=sctp \
    -e APRSC_UPLINK_TYPE=ro \
    -e APRSC_UPLINK_BIND=::1 \
    -e APRSC_UPLINK_TLS_CA=/etc/ssl/certs/ca-certificates.crt

# 7. Custom ports and the escape hatches
run_case "custom ports and extra config" \
    -e APRSC_SERVER_ID=N0CALL \
    -e APRSC_PASSCODE=12345 \
    -e APRSC_FULL_FEED_PORT=20152 \
    -e APRSC_IGATE_PORT=24580 \
    -e APRSC_UDP_SUBMIT_PORT=9080 \
    -e APRSC_HTTP_STATUS_PORT=24501 \
    -e APRSC_HTTP_UPLOAD_PORT=9080 \
    -e APRSC_EXTRA_LISTEN='Listen "Client only" clientonly tcp :: 24581' \
    -e APRSC_EXTRA_UPLINK='Uplink "Core rotate" ro sctp rotate.aprs2.net 10151 is2' \
    -e APRSC_EXTRA_CONFIG='FileLimit 20000'

echo "=========================================="
if [ "$FAILED" -gt 0 ]; then
    echo "✗ $FAILED of $RUN configuration case(s) failed"
    echo "=========================================="
    exit 1
fi
echo "✓ All $RUN generated configurations parsed cleanly"
echo "=========================================="
exit 0
