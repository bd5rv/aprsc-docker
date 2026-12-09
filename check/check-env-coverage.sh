#!/bin/sh
# check-env-coverage.sh
#
# Verify that every configuration option of the upstream aprsc release used by
# this image can be set from an environment variable of entrypoint.sh.
#
# This is the guard against the mistake this repository already made once:
# aprsc was upgraded to 3.0.2 (which added IS2 listeners, IS2 peering and
# several new directives) while entrypoint.sh was left untouched, so part of
# the new configuration could not be reached from the environment.
#
# What it does:
#   1. downloads src/config.c of the pinned upstream ref (or uses --config-c)
#   2. extracts every configuration directive, Listen port type, Listen option,
#      Uplink type, Uplink protocol and Uplink option
#   3. requires a row for each of them in check/env-coverage.txt
#   4. requires the mapped environment variable to be referenced in
#      entrypoint.sh, and the option itself to be emitted by it
#      (a handler of APRSC_EXTRA_CONFIG is accepted as an explicit passthrough)
#
# Usage:
#   ./check/check-env-coverage.sh                 # check the pinned ref
#   ./check/check-env-coverage.sh --ref main      # check another ref
#   ./check/check-env-coverage.sh --config-c FILE # check a local config.c
#   ./check/check-env-coverage.sh --verbose       # list every passing check
#
# Exit status: 0 = complete coverage, 1 = a gap, 2 = could not run the check.

set -eu

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$SCRIPT_DIR/.." && pwd)
ENTRYPOINT="$ROOT/entrypoint.sh"
DOCKERFILE="$ROOT/Dockerfile"
MAP="$SCRIPT_DIR/env-coverage.txt"
MAPNAME=$(basename "$MAP")
UPSTREAM_RAW="${UPSTREAM_RAW:-https://raw.githubusercontent.com/hessu/aprsc}"

REF=""
CONFIG_C=""
VERBOSE=no

while [ $# -gt 0 ]; do
    case "$1" in
        --ref) REF="${2:-}"; shift 2 ;;
        --ref=*) REF="${1#*=}"; shift ;;
        --config-c) CONFIG_C="${2:-}"; shift 2 ;;
        --config-c=*) CONFIG_C="${1#*=}"; shift ;;
        --verbose|-v) VERBOSE=yes; shift ;;
        -h|--help) sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown argument: $1" >&2; exit 2 ;;
    esac
done

for f in "$ENTRYPOINT" "$MAP"; do
    [ -f "$f" ] || { echo "ERROR: missing $f" >&2; exit 2; }
done

TMPDIR=$(mktemp -d)
# shellcheck disable=SC2329  # invoked by trap
cleanup() { rm -rf "$TMPDIR"; }
trap cleanup EXIT INT TERM

# --- locate upstream config.c ---------------------------------------------
if [ -z "$CONFIG_C" ]; then
    if [ -z "$REF" ] && [ -f "$DOCKERFILE" ]; then
        # APRSC_REF default from the Dockerfile is the upstream ref we ship
        REF=$(sed -n 's/^[[:space:]]*ARG[[:space:]]*APRSC_REF=//p' "$DOCKERFILE" | head -1)
    fi
    REF="${REF:-main}"
    CONFIG_C="$TMPDIR/config.c"
    URL="$UPSTREAM_RAW/$REF/src/config.c"
    echo "Fetching $URL"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$URL" -o "$CONFIG_C" || {
            echo "ERROR: could not download $URL" >&2; exit 2; }
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$CONFIG_C" "$URL" || {
            echo "ERROR: could not download $URL" >&2; exit 2; }
    else
        echo "ERROR: need curl or wget (or pass --config-c)" >&2
        exit 2
    fi
else
    [ -f "$CONFIG_C" ] || { echo "ERROR: $CONFIG_C not found" >&2; exit 2; }
    REF="local file"
fi

[ -s "$CONFIG_C" ] || { echo "ERROR: $CONFIG_C is empty" >&2; exit 2; }

# --- extraction helpers ---------------------------------------------------

# Print the body of a "int do_<name>(...)" function (definition, not prototype)
fn_block() {
    awk -v name="int do_$1(" '
        !started && index($0, name) == 1 && $0 ~ /;[[:space:]]*$/ { next }
        !started && index($0, name) == 1 { started = 1 }
        started { print }
        started && /^}/ { exit }
    ' "$CONFIG_C"
}

# Top level directives from the cfg_cmds[] table
extract_directives() {
    sed -n '/^static struct cfgcmd cfg_cmds\[\]/,/^};/p' "$CONFIG_C" |
        grep -oE '\{[[:space:]]*"[A-Za-z0-9_]+"' |
        sed 's/.*"\(.*\)"/\1/' | tr '[:upper:]' '[:lower:]' | sort -u
}

# Option names compared with argv[<index>] inside a do_* function
extract_args() {
    fn_block "$1" |
        grep -oE "strcasecmp\(argv\\[$2\\],[[:space:]]*\"[A-Za-z0-9_]+\"\)" |
        sed 's/.*"\(.*\)".*/\1/' | tr '[:upper:]' '[:lower:]' | sort -u
}

# Aliases that upstream accepts but that are not separate features
filter_aliases() {
    grep -v -e '^ssl' -e '^userfilter$' || true
}

extract_directives > "$TMPDIR/directive.names"
extract_args listen 2 | filter_aliases > "$TMPDIR/listen-type.names"
extract_args listen i | filter_aliases > "$TMPDIR/listen-option.names"
extract_args uplink 2 | filter_aliases > "$TMPDIR/uplink-type.names"
extract_args uplink 3 | filter_aliases > "$TMPDIR/uplink-proto.names"
extract_args uplink i | filter_aliases > "$TMPDIR/uplink-option.names"

if [ ! -s "$TMPDIR/directive.names" ]; then
    echo "ERROR: could not extract any directive from $CONFIG_C" >&2
    exit 2
fi

# --- comparison -----------------------------------------------------------

FAILED=0
CHECKED=0
HANDLED="$TMPDIR/handled"

fail() {
    FAILED=$((FAILED + 1))
    printf 'FAIL  %s\n' "$*"
}

# check_option <kind> <upstream name>
check_option() {
    _kind="$1"
    _name="$2"

    _handler=$(awk -v k="$_kind" -v n="$_name" \
        '$1 == k && $2 == n { print $3; exit }' "$MAP")

    if [ -z "$_handler" ]; then
        fail "$_kind '$_name' has no environment variable ($MAP)"
        echo "      -> add a row, implement the variable in entrypoint.sh"
        return 0
    fi

    echo "$_kind $_name" >> "$HANDLED"

    # Verbatim escape hatches count as coverage, but they are worth a notice:
    # the option works, it just has no dedicated variable.
    case "$_handler" in
        APRSC_EXTRA_CONFIG|APRSC_EXTRA_LISTEN|APRSC_EXTRA_UPLINK)
            printf 'NOTE  %-14s %-24s only reachable via %s\n' \
                "$_kind" "$_name" "$_handler"
            CHECKED=$((CHECKED + 1))
            return 0
            ;;
    esac

    if ! grep -q -- "$_handler" "$ENTRYPOINT"; then
        fail "$_kind '$_name' is mapped to $_handler, which entrypoint.sh never reads"
        return 0
    fi

    # Enum-like values (uplink type/protocol) are passed through verbatim, so
    # only the variable needs to exist. Everything else must also be emitted.
    case "$_kind" in
        uplink-type|uplink-proto) ;;
        *)
            if ! grep -qi -- "$_name" "$ENTRYPOINT"; then
                fail "$_kind '$_name' is mapped to $_handler, but entrypoint.sh never emits '$_name'"
                echo "      -> directive names are case-insensitive but must match upstream spelling"
                return 0
            fi
            ;;
    esac

    [ "$VERBOSE" = yes ] && printf 'ok    %-14s %-24s %s\n' "$_kind" "$_name" "$_handler"
    CHECKED=$((CHECKED + 1))
    return 0
}

echo "Checking aprsc environment coverage (upstream ref: $REF)"
echo

for kind in directive listen-type listen-option uplink-type uplink-proto uplink-option; do
    while IFS= read -r name; do
        [ -n "$name" ] || continue
        check_option "$kind" "$name"
    done < "$TMPDIR/$kind.names"
done

# Rows in the map that upstream no longer has (renamed or dropped)
touch "$HANDLED"
STALE=0
while IFS= read -r line; do
    case "$line" in
        ''|'#'*) continue ;;
    esac
    kind=$(echo "$line" | awk '{ print $1 }')
    name=$(echo "$line" | awk '{ print $2 }')
    handler=$(echo "$line" | awk '{ print $3 }')
    [ -n "${handler:-}" ] || { fail "malformed row: $line"; continue; }
    if ! grep -qx "$kind $name" "$HANDLED"; then
        STALE=$((STALE + 1))
        printf 'WARN  %s '%s' is in %s but not in upstream %s\n' \
            "$kind" "$name" "$MAPNAME" "$REF"
    fi
done < "$MAP"

echo
if [ "$FAILED" -gt 0 ]; then
    echo "FAILED: $FAILED gap(s) between aprsc configuration and environment variables."
    echo "See check/env-coverage.txt for the expected mapping."
    exit 1
fi

if [ "$STALE" -gt 0 ]; then
    echo "Coverage complete ($CHECKED options), $STALE stale mapping row(s) to clean up."
else
    echo "Coverage complete: all $CHECKED aprsc configuration options are settable from the environment."
fi
exit 0
