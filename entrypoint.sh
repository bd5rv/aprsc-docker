#!/bin/sh
# aprsc Docker entrypoint script
#
# Generates /etc/aprsc/aprsc.conf from APRSC_* environment variables when no
# configuration file is present (or when APRSC_FORCE_CONFIG=yes).
#
# IMPORTANT: every configuration directive that aprsc understands should be
# reachable from an environment variable. The mapping between upstream
# directives and the variables below is tracked in check/env-coverage.txt and
# enforced by check/check-env-coverage.sh (also run by CI), so that a future
# aprsc upgrade cannot silently introduce options this entrypoint can not set.
#
# Anything not covered here can always be appended verbatim with
# APRSC_EXTRA_CONFIG.

set -eu

CONFIG_FILE="${APRSC_CONFIG_FILE:-/etc/aprsc/aprsc.conf}"
FORCE_CONFIG="${APRSC_FORCE_CONFIG:-no}"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

is_yes() {
    case "$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')" in
        yes|true|1|on) return 0 ;;
        *) return 1 ;;
    esac
}

# emit <Directive> <value>  -- only when the value is non-empty
emit() {
    if [ -n "${2:-}" ]; then
        printf '%s %s\n' "$1" "$2"
    fi
}

# emit_quoted <Directive> <value>  -- quoted value, only when non-empty
emit_quoted() {
    if [ -n "${2:-}" ]; then
        printf '%s "%s"\n' "$1" "$2"
    fi
}

# emit_list <Directive> <space separated values>
# Repeatable directives such as "DisallowLoginCall glob1 glob2"
emit_list() {
    if [ -n "${2:-}" ]; then
        for _v in $2; do
            printf '%s %s\n' "$1" "$_v"
        done
    fi
}

# _tls_options <key> <cert> <ca> <crl> -- emit "tlskey X tlscert Y ..."
_tls_options() {
    _o=""
    [ -n "$1" ] && _o="$_o tlskey $1"
    [ -n "$2" ] && _o="$_o tlscert $2"
    [ -n "$3" ] && _o="$_o tlsca $3"
    [ -n "$4" ] && _o="$_o tlscrl $4"
    printf '%s' "$_o"
}

# emit_lines <Directive> <multi-line value>
# Prefixes each non-empty line of a multi-line value with the directive name.
emit_lines() {
    [ -n "${2:-}" ] || return 0
    printf '%s\n' "$2" | while IFS= read -r _line; do
        if [ -n "$_line" ]; then
            printf '%s %s\n' "$1" "$_line"
        else
            :
        fi
    done
    return 0
}

# listen <name> <porttype> <proto> <port> [options...]
listen() {
    _name="$1"; _type="$2"; _proto="$3"; _port="$4"
    shift 4
    printf 'Listen "%s" %s %s %s %s' \
        "$_name" "$_type" "$_proto" "$APRSC_LISTEN_ADDR" "$_port"
    for _opt in "$@"; do
        printf ' %s' "$_opt"
    done
    printf '\n'
}

# ---------------------------------------------------------------------------
# Defaults
# ---------------------------------------------------------------------------

# Server identification
APRSC_SERVER_ID="${APRSC_SERVER_ID:-NOCALL}"
APRSC_PASSCODE="${APRSC_PASSCODE:--1}"
APRSC_MY_ADMIN="${APRSC_MY_ADMIN:-Docker User}"
APRSC_MY_EMAIL="${APRSC_MY_EMAIL:-root@localhost}"

# Directories and logging
APRSC_RUN_DIR="${APRSC_RUN_DIR:-/var/run/aprsc}"
APRSC_LOG_ROTATE="${APRSC_LOG_ROTATE:-10 5}"

# Intervals and timers (empty = upstream default)
APRSC_UPSTREAM_TIMEOUT="${APRSC_UPSTREAM_TIMEOUT:-15s}"
APRSC_CLIENT_TIMEOUT="${APRSC_CLIENT_TIMEOUT:-48h}"
APRSC_LOGIN_TIMEOUT="${APRSC_LOGIN_TIMEOUT:-}"
APRSC_STATS_INTERVAL="${APRSC_STATS_INTERVAL:-}"
APRSC_EXPIRY_INTERVAL="${APRSC_EXPIRY_INTERVAL:-}"
APRSC_LAST_POSITION_CACHE="${APRSC_LAST_POSITION_CACHE:-}"

# Resources and tuning (empty = upstream default)
APRSC_MAX_CLIENTS="${APRSC_MAX_CLIENTS:-500}"
APRSC_FILE_LIMIT="${APRSC_FILE_LIMIT:-10000}"
APRSC_WORKER_THREADS="${APRSC_WORKER_THREADS:-}"
APRSC_IBUF_SIZE="${APRSC_IBUF_SIZE:-}"
APRSC_OBUF_SIZE="${APRSC_OBUF_SIZE:-}"

# Listeners
APRSC_LISTEN_ADDR="${APRSC_LISTEN_ADDR:-::}"

APRSC_ENABLE_FULL_FEED="${APRSC_ENABLE_FULL_FEED:-yes}"
APRSC_FULL_FEED_NAME="${APRSC_FULL_FEED_NAME:-Full feed}"
APRSC_FULL_FEED_PORT="${APRSC_FULL_FEED_PORT:-10152}"
APRSC_FULL_FEED_HIDDEN="${APRSC_FULL_FEED_HIDDEN:-yes}"
APRSC_FULL_FEED_MAX_CLIENTS="${APRSC_FULL_FEED_MAX_CLIENTS:-}"
APRSC_FULL_FEED_ACL="${APRSC_FULL_FEED_ACL:-}"

APRSC_ENABLE_IGATE="${APRSC_ENABLE_IGATE:-yes}"
APRSC_IGATE_NAME="${APRSC_IGATE_NAME:-Client-Defined Filters}"
APRSC_IGATE_PORT="${APRSC_IGATE_PORT:-14580}"
APRSC_IGATE_HIDDEN="${APRSC_IGATE_HIDDEN:-no}"
APRSC_IGATE_FILTER="${APRSC_IGATE_FILTER:-}"
APRSC_IGATE_MAX_CLIENTS="${APRSC_IGATE_MAX_CLIENTS:-}"
APRSC_IGATE_ACL="${APRSC_IGATE_ACL:-}"
APRSC_IGATE_TLS_KEY="${APRSC_IGATE_TLS_KEY:-}"
APRSC_IGATE_TLS_CERT="${APRSC_IGATE_TLS_CERT:-}"
APRSC_IGATE_TLS_CA="${APRSC_IGATE_TLS_CA:-}"
APRSC_IGATE_TLS_CRL="${APRSC_IGATE_TLS_CRL:-}"

APRSC_ENABLE_UDP_SUBMIT="${APRSC_ENABLE_UDP_SUBMIT:-yes}"
APRSC_UDP_SUBMIT_PORT="${APRSC_UDP_SUBMIT_PORT:-8080}"
APRSC_UDP_SUBMIT_NAME="${APRSC_UDP_SUBMIT_NAME:-UDP submit}"

# IS2 ports (aprsc 3.x): binary APRS-IS protocol listeners
APRSC_ENABLE_IS2_FULL_FEED="${APRSC_ENABLE_IS2_FULL_FEED:-no}"
APRSC_IS2_FULL_FEED_PORT="${APRSC_IS2_FULL_FEED_PORT:-10153}"
APRSC_IS2_FULL_FEED_NAME="${APRSC_IS2_FULL_FEED_NAME:-IS2 Full feed}"
APRSC_ENABLE_IS2_IGATE="${APRSC_ENABLE_IS2_IGATE:-no}"
APRSC_IS2_IGATE_PORT="${APRSC_IS2_IGATE_PORT:-14581}"
APRSC_IS2_IGATE_NAME="${APRSC_IS2_IGATE_NAME:-IS2 Client-Defined Filters}"

# Duplicate feed (packets dropped by dupe filtering)
APRSC_ENABLE_DUPE_FEED="${APRSC_ENABLE_DUPE_FEED:-no}"
APRSC_DUPE_FEED_PORT="${APRSC_DUPE_FEED_PORT:-10154}"
APRSC_DUPE_FEED_NAME="${APRSC_DUPE_FEED_NAME:-Dupe feed}"
APRSC_ENABLE_IS2_DUPE_FEED="${APRSC_ENABLE_IS2_DUPE_FEED:-no}"
APRSC_IS2_DUPE_FEED_PORT="${APRSC_IS2_DUPE_FEED_PORT:-10155}"
APRSC_IS2_DUPE_FEED_NAME="${APRSC_IS2_DUPE_FEED_NAME:-IS2 Dupe feed}"

# Turn off the in-band plaintext -> IS2 upgrade offer
APRSC_NO_IS2_UPGRADE="${APRSC_NO_IS2_UPGRADE:-no}"

# HTTP
APRSC_HTTP_STATUS_PORT="${APRSC_HTTP_STATUS_PORT:-14501}"
APRSC_HTTP_UPLOAD_PORT="${APRSC_HTTP_UPLOAD_PORT:-8080}"
APRSC_HTTP_MAX_CLIENTS="${APRSC_HTTP_MAX_CLIENTS:-}"
APRSC_HTTP_STATUS_OPTIONS="${APRSC_HTTP_STATUS_OPTIONS:-}"

# Uplink
APRSC_UPLINK_ENABLED="${APRSC_UPLINK_ENABLED:-no}"
APRSC_UPLINK_SERVER="${APRSC_UPLINK_SERVER:-rotate.aprs2.net}"
APRSC_UPLINK_PORT="${APRSC_UPLINK_PORT:-10152}"
APRSC_UPLINK_TYPE="${APRSC_UPLINK_TYPE:-full}"
APRSC_UPLINK_PROTO="${APRSC_UPLINK_PROTO:-tcp}"
APRSC_UPLINK_NAME="${APRSC_UPLINK_NAME:-}"
APRSC_UPLINK_BIND="${APRSC_UPLINK_BIND:-}"
APRSC_UPLINK_IS2="${APRSC_UPLINK_IS2:-no}"
APRSC_UPLINK_TLS_KEY="${APRSC_UPLINK_TLS_KEY:-}"
APRSC_UPLINK_TLS_CERT="${APRSC_UPLINK_TLS_CERT:-}"
APRSC_UPLINK_TLS_CA="${APRSC_UPLINK_TLS_CA:-}"
APRSC_UPLINK_TLS_CRL="${APRSC_UPLINK_TLS_CRL:-}"

# IS2 peering / core server options (aprsc 3.x)
# Multi-line, one configuration line body per entry:
#   APRSC_PEERGROUP="core1 udp 192.0.2.1:10152 198.51.100.1:10152"
#   APRSC_PEERGROUP_KEY="1 s3cretkey"
APRSC_PEERGROUP="${APRSC_PEERGROUP:-}"
APRSC_PEERGROUP_KEY="${APRSC_PEERGROUP_KEY:-}"
APRSC_PEERGROUP_KEY_TRANSMIT="${APRSC_PEERGROUP_KEY_TRANSMIT:-}"
APRSC_Q_PROTOCOL_ID="${APRSC_Q_PROTOCOL_ID:-}"
APRSC_DISALLOW_OTHER_Q_PROTOCOLS="${APRSC_DISALLOW_OTHER_Q_PROTOCOLS:-}"
APRSC_DISALLOW_UNVERIFIED="${APRSC_DISALLOW_UNVERIFIED:-}"
APRSC_IS2_RECEIVED="${APRSC_IS2_RECEIVED:-}"
APRSC_IS2_RECEIVED_ADDR="${APRSC_IS2_RECEIVED_ADDR:-}"
APRSC_IS2_RECEIVED_AGE_DROP="${APRSC_IS2_RECEIVED_AGE_DROP:-}"
APRSC_QUIRKS_MODE="${APRSC_QUIRKS_MODE:-}"
APRSC_FAKE_VERSION="${APRSC_FAKE_VERSION:-}"
APRSC_DISALLOW_LOGIN_CALL="${APRSC_DISALLOW_LOGIN_CALL:-}"
APRSC_DISALLOW_SOURCE_CALL="${APRSC_DISALLOW_SOURCE_CALL:-}"
APRSC_DISALLOW_IGATE_CALL="${APRSC_DISALLOW_IGATE_CALL:-}"

# Verbatim escape hatches (one or more complete configuration lines)
APRSC_EXTRA_LISTEN="${APRSC_EXTRA_LISTEN:-}"
APRSC_EXTRA_UPLINK="${APRSC_EXTRA_UPLINK:-}"
APRSC_EXTRA_CONFIG="${APRSC_EXTRA_CONFIG:-}"

# ---------------------------------------------------------------------------
# Configuration generation
# ---------------------------------------------------------------------------

generate_config() {
    _tmp="${CONFIG_FILE}.tmp.$$"

    {
        echo "# aprsc configuration - generated from environment variables"
        echo "# $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
        echo "# Changes are lost when the container is recreated."
        echo

        echo "# Server identification"
        echo "ServerId $APRSC_SERVER_ID"
        echo "PassCode $APRSC_PASSCODE"
        emit_quoted MyAdmin "$APRSC_MY_ADMIN"
        emit MyEmail "$APRSC_MY_EMAIL"
        echo

        echo "# Directories"
        echo "RunDir $APRSC_RUN_DIR"
        echo

        echo "# Logging"
        emit LogRotate "$APRSC_LOG_ROTATE"
        echo

        echo "# Timeouts and intervals"
        emit UpstreamTimeout "$APRSC_UPSTREAM_TIMEOUT"
        emit ClientTimeout "$APRSC_CLIENT_TIMEOUT"
        emit LoginTimeout "$APRSC_LOGIN_TIMEOUT"
        emit StatsInterval "$APRSC_STATS_INTERVAL"
        emit ExpiryInterval "$APRSC_EXPIRY_INTERVAL"
        emit LastPositionCache "$APRSC_LAST_POSITION_CACHE"
        echo

        echo "# Resources"
        emit MaxClients "$APRSC_MAX_CLIENTS"
        emit FileLimit "$APRSC_FILE_LIMIT"
        emit WorkerThreads "$APRSC_WORKER_THREADS"
        emit IBufSize "$APRSC_IBUF_SIZE"
        emit OBufSize "$APRSC_OBUF_SIZE"
        echo

        echo "# Listeners"
        if is_yes "$APRSC_ENABLE_FULL_FEED"; then
            _opts=""
            [ -n "$APRSC_FULL_FEED_MAX_CLIENTS" ] &&
                _opts="$_opts maxclients $APRSC_FULL_FEED_MAX_CLIENTS"
            [ -n "$APRSC_FULL_FEED_ACL" ] && _opts="$_opts acl $APRSC_FULL_FEED_ACL"
            is_yes "$APRSC_FULL_FEED_HIDDEN" && _opts="$_opts hidden"
            is_yes "$APRSC_NO_IS2_UPGRADE" && _opts="$_opts noIS2upgrade"
            # shellcheck disable=SC2086,SC2090
            listen "$APRSC_FULL_FEED_NAME" fullfeed tcp "$APRSC_FULL_FEED_PORT" $_opts
            # shellcheck disable=SC2086,SC2090
            listen "" fullfeed udp "$APRSC_FULL_FEED_PORT" $_opts
            echo
        fi

        if is_yes "$APRSC_ENABLE_IGATE"; then
            _opts=""
            # shellcheck disable=SC2089  # the quotes belong to the aprsc config file
            [ -n "$APRSC_IGATE_FILTER" ] && _opts="$_opts filter \"$APRSC_IGATE_FILTER\""
            [ -n "$APRSC_IGATE_MAX_CLIENTS" ] &&
                _opts="$_opts maxclients $APRSC_IGATE_MAX_CLIENTS"
            [ -n "$APRSC_IGATE_ACL" ] && _opts="$_opts acl $APRSC_IGATE_ACL"
            is_yes "$APRSC_IGATE_HIDDEN" && _opts="$_opts hidden"
            is_yes "$APRSC_NO_IS2_UPGRADE" && _opts="$_opts noIS2upgrade"
            # TLS is TCP-only: the UDP listener must not get the tls options
            _tls=""
            _tls="$(_tls_options "$APRSC_IGATE_TLS_KEY" "$APRSC_IGATE_TLS_CERT" \
                              "$APRSC_IGATE_TLS_CA" "$APRSC_IGATE_TLS_CRL")"
            # shellcheck disable=SC2086,SC2090
            listen "$APRSC_IGATE_NAME" igate tcp "$APRSC_IGATE_PORT" $_opts $_tls
            # shellcheck disable=SC2086,SC2090
            listen "" igate udp "$APRSC_IGATE_PORT" $_opts
            echo
        fi

        if is_yes "$APRSC_ENABLE_UDP_SUBMIT"; then
            listen "$APRSC_UDP_SUBMIT_NAME" udpsubmit udp "$APRSC_UDP_SUBMIT_PORT"
            echo
        fi

        if is_yes "$APRSC_ENABLE_IS2_FULL_FEED"; then
            _opts=""
            [ -n "$APRSC_FULL_FEED_MAX_CLIENTS" ] &&
                _opts="$_opts maxclients $APRSC_FULL_FEED_MAX_CLIENTS"
            is_yes "$APRSC_FULL_FEED_HIDDEN" && _opts="$_opts hidden"
            # shellcheck disable=SC2086,SC2090
            listen "$APRSC_IS2_FULL_FEED_NAME" is2fullfeed tcp "$APRSC_IS2_FULL_FEED_PORT" $_opts
        fi

        if is_yes "$APRSC_ENABLE_IS2_IGATE"; then
            _opts=""
            # shellcheck disable=SC2089  # the quotes belong to the aprsc config file
            [ -n "$APRSC_IGATE_FILTER" ] && _opts="$_opts filter \"$APRSC_IGATE_FILTER\""
            [ -n "$APRSC_IGATE_MAX_CLIENTS" ] &&
                _opts="$_opts maxclients $APRSC_IGATE_MAX_CLIENTS"
            is_yes "$APRSC_IGATE_HIDDEN" && _opts="$_opts hidden"
            _tls="$(_tls_options "$APRSC_IGATE_TLS_KEY" "$APRSC_IGATE_TLS_CERT" \
                              "$APRSC_IGATE_TLS_CA" "$APRSC_IGATE_TLS_CRL")"
            # shellcheck disable=SC2086,SC2090
            listen "$APRSC_IS2_IGATE_NAME" is2igate tcp "$APRSC_IS2_IGATE_PORT" $_opts $_tls
        fi

        if is_yes "$APRSC_ENABLE_DUPE_FEED"; then
            listen "$APRSC_DUPE_FEED_NAME" dupefeed tcp "$APRSC_DUPE_FEED_PORT"
        fi

        if is_yes "$APRSC_ENABLE_IS2_DUPE_FEED"; then
            listen "$APRSC_IS2_DUPE_FEED_NAME" is2dupefeed tcp "$APRSC_IS2_DUPE_FEED_PORT"
        fi

        if [ -n "$APRSC_EXTRA_LISTEN" ]; then
            echo
            echo "# Extra listeners (APRSC_EXTRA_LISTEN)"
            printf '%s\n' "$APRSC_EXTRA_LISTEN"
        fi
        echo

        echo "# Uplink"
        if is_yes "$APRSC_UPLINK_ENABLED"; then
            _name="${APRSC_UPLINK_NAME:-$APRSC_UPLINK_SERVER}"
            _opts=""
            is_yes "$APRSC_UPLINK_IS2" && _opts="$_opts is2"
            _opts="$_opts $(_tls_options "$APRSC_UPLINK_TLS_KEY" "$APRSC_UPLINK_TLS_CERT" \
                                 "$APRSC_UPLINK_TLS_CA" "$APRSC_UPLINK_TLS_CRL")"
            # trim/collapse the accumulated option list
            _opts="$(printf '%s' "$_opts" | tr -s ' ' | sed -e 's/^ *//' -e 's/ *$//')"
            printf 'Uplink "%s" %s %s %s %s' \
                "$_name" "$APRSC_UPLINK_TYPE" "$APRSC_UPLINK_PROTO" \
                "$APRSC_UPLINK_SERVER" "$APRSC_UPLINK_PORT"
            if [ -n "$_opts" ]; then
                printf ' %s\n' "$_opts"
            else
                printf '\n'
            fi
            emit UplinkBind "$APRSC_UPLINK_BIND"
        fi
        if [ -n "$APRSC_EXTRA_UPLINK" ]; then
            printf '%s\n' "$APRSC_EXTRA_UPLINK"
        fi
        echo

        echo "# HTTP"
        emit HTTPStatus "0.0.0.0 $APRSC_HTTP_STATUS_PORT"
        emit HTTPUpload "0.0.0.0 $APRSC_HTTP_UPLOAD_PORT"
        emit HTTPStatusOptions "$APRSC_HTTP_STATUS_OPTIONS"
        emit HTTPMaxClients "$APRSC_HTTP_MAX_CLIENTS"
        echo

        echo "# IS2 core/peer options"
        emit_lines Peergroup "$APRSC_PEERGROUP"
        emit_lines PeergroupKey "$APRSC_PEERGROUP_KEY"
        emit PeergroupKeyTransmit "$APRSC_PEERGROUP_KEY_TRANSMIT"
        emit q_protocol_id "$APRSC_Q_PROTOCOL_ID"
        emit disallow_other_q_protocols "$APRSC_DISALLOW_OTHER_Q_PROTOCOLS"
        emit disallow_unverified "$APRSC_DISALLOW_UNVERIFIED"
        emit is2received "$APRSC_IS2_RECEIVED"
        emit is2receivedaddr "$APRSC_IS2_RECEIVED_ADDR"
        emit is2receivedagedrop "$APRSC_IS2_RECEIVED_AGE_DROP"
        emit quirks_mode "$APRSC_QUIRKS_MODE"
        emit fake_version "$APRSC_FAKE_VERSION"
        emit_list disallowlogincall "$APRSC_DISALLOW_LOGIN_CALL"
        emit_list disallowsourcecall "$APRSC_DISALLOW_SOURCE_CALL"
        emit_list disallowigatecall "$APRSC_DISALLOW_IGATE_CALL"
        echo

        if [ -n "$APRSC_EXTRA_CONFIG" ]; then
            echo "# Extra configuration (APRSC_EXTRA_CONFIG)"
            printf '%s\n' "$APRSC_EXTRA_CONFIG"
        fi
    } > "$_tmp"

    mv "$_tmp" "$CONFIG_FILE"
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

if [ ! -f "$CONFIG_FILE" ] || is_yes "$FORCE_CONFIG"; then
    if [ -f "$CONFIG_FILE" ]; then
        echo "Regenerating configuration at $CONFIG_FILE (APRSC_FORCE_CONFIG=yes)"
    else
        echo "No configuration file found at $CONFIG_FILE"
    fi
    echo "Generating configuration from environment variables..."

    mkdir -p "$(dirname "$CONFIG_FILE")"
    generate_config

    echo "Configuration file generated successfully"
    echo "Server ID: $APRSC_SERVER_ID"
    echo "Uplink enabled: $APRSC_UPLINK_ENABLED"

    if [ "$APRSC_SERVER_ID" = "NOCALL" ]; then
        echo ""
        echo "WARNING: Using default callsign 'NOCALL'"
        echo "Please set APRSC_SERVER_ID environment variable to your callsign"
        echo "Example: -e APRSC_SERVER_ID=YOUR-CALL"
    fi

    if [ "$APRSC_PASSCODE" = "-1" ]; then
        echo ""
        echo "WARNING: Using invalid passcode"
        echo "Please set APRSC_PASSCODE environment variable"
        echo "Generate at: https://apps.magicbug.co.uk/passcode/"
    fi
else
    echo "Using existing configuration file: $CONFIG_FILE"
    echo "(set APRSC_FORCE_CONFIG=yes to regenerate it from environment variables)"
fi

# Execute aprsc with all arguments
exec "$@"
