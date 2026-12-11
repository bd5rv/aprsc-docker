#!/bin/bash
# Publish DOCKER_HUB_OVERVIEW.md as the Docker Hub repository description.
#
# The Docker Hub page has no idea about this git repository: without this the
# published text silently drifts from the docs (that is how the IS2 sections
# and the badge fixes stayed invisible on the Hub). Run it from CI after a
# publish, or manually:
#
#   DOCKERHUB_TOKEN=... DOCKERHUB_USERNAME=bd5rv ./.../update-dockerhub-description.sh
#
# Credentials: DOCKERHUB_TOKEN (a Docker Hub personal access token with write
# access) - or, locally, whatever `docker login` already stored.
#
# Env: DOCKERHUB_IMAGE (default bd5rv/aprsc), SOURCE (default
#      DOCKER_HUB_OVERVIEW.md), DRY_RUN=1 to render the payload without sending.

set -euo pipefail

IMAGE="${DOCKERHUB_IMAGE:-bd5rv/aprsc}"
NAMESPACE="${IMAGE%%/*}"
REPO="${IMAGE##*/}"
SOURCE="${SOURCE:-DOCKER_HUB_OVERVIEW.md}"
API="https://hub.docker.com/v2"

[ -f "$SOURCE" ] || { echo "ERROR: $SOURCE not found (run from the repo root)" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "ERROR: jq is required" >&2; exit 1; }

PAYLOAD=$(mktemp)
trap 'rm -f "$PAYLOAD"' EXIT

jq -Rs '{full_description: .}' "$SOURCE" > "$PAYLOAD"
echo "Source: $SOURCE ($(wc -c < "$SOURCE") bytes)"
echo "Target: https://hub.docker.com/r/${NAMESPACE}/${REPO}"

if [ "${DRY_RUN:-0}" = "1" ]; then
    echo "DRY_RUN=1 - payload written to stdout, nothing sent"
    cat "$PAYLOAD"
    exit 0
fi

# The description points at badge SVGs served from the GitHub mirror. If those
# are not there yet, publishing would put broken images on the Hub page, so
# check them first (this is why the job runs after sync-to-github).
echo "Checking image URLs referenced by $SOURCE..."
MISSING=0
# shellcheck disable=SC2013  # URLs never contain whitespace
for url in $(grep -oE 'https://raw\.githubusercontent\.com/[^)">  ]+' "$SOURCE" | sort -u); do
    code=$(curl -sSL -o /dev/null -w '%{http_code}' "$url" || true)
    if [ "$code" = "200" ]; then
        echo "  ok    $url"
    else
        echo "  MISSING ($code) $url" >&2
        MISSING=$((MISSING + 1))
    fi
done
if [ "$MISSING" -gt 0 ]; then
    echo "ERROR: $MISSING referenced image(s) are not available - not publishing" >&2
    exit 1
fi


# --- credentials -----------------------------------------------------------
USERNAME="${DOCKERHUB_USERNAME:-$NAMESPACE}"
TOKEN="${DOCKERHUB_TOKEN:-}"

if [ -z "$TOKEN" ]; then
    CFG="${HOME}/.docker/config.json"
    if [ -f "$CFG" ]; then
        AUTH_B64=$(jq -r '.auths["https://index.docker.io/v1/"].auth // empty' "$CFG")
        if [ -n "$AUTH_B64" ]; then
            CREDS=$(printf '%s' "$AUTH_B64" | base64 -d 2>/dev/null || true)
            if [ -n "$CREDS" ]; then
                USERNAME="${CREDS%%:*}"
                TOKEN="${CREDS#*:}"
                echo "Using the Docker Hub credential from $CFG"
            fi
        fi
    fi
fi

[ -n "$TOKEN" ] || { echo "ERROR: no Docker Hub token (set DOCKERHUB_TOKEN)" >&2; exit 1; }

# --- request helpers -------------------------------------------------------
# Sends the payload with the current $TOKEN, prints the HTTP status code
patch_description() {
    curl -sS -o /tmp/hub-patch.json -w '%{http_code}' \
        -X PATCH \
        -H "Authorization: Bearer ${TOKEN}" \
        -H 'Content-Type: application/json' \
        --data @"$PAYLOAD" \
        "${API}/repositories/${NAMESPACE}/${REPO}/"
}

echo ""
echo "Updating the description..."
CODE=$(patch_description || true)

# A personal access token is normally accepted directly; if it is not, trade
# username + token for a JWT and retry.
if [ "$CODE" = "401" ]; then
    echo "Bearer token rejected, requesting a JWT..."
    JWT=$(curl -sS -X POST -H 'Content-Type: application/json' \
        --data "$(jq -nc --arg u "$USERNAME" --arg p "$TOKEN" '{username:$u,password:$p}')" \
        "${API}/users/login" | jq -r '.token // empty')
    if [ -n "$JWT" ]; then
        TOKEN="$JWT"
        CODE=$(patch_description || true)
    fi
fi

if [ "$CODE" != "200" ] && [ "$CODE" != "201" ]; then
    echo "ERROR: Docker Hub returned HTTP $CODE" >&2
    head -c 500 /tmp/hub-patch.json >&2 || true
    echo >&2
    exit 1
fi

# --- verify ----------------------------------------------------------------
echo "Verifying..."
curl -sS "${API}/repositories/${NAMESPACE}/${REPO}/" -o /tmp/hub-repo.json
jq -r '.full_description // ""' /tmp/hub-repo.json > /tmp/hub-live.md

# Docker Hub normalises the trailing newline, so compare the content itself
if [ "$(cat "$SOURCE")" = "$(cat /tmp/hub-live.md)" ]; then
    echo "OK: the Docker Hub description matches $SOURCE"
else
    echo "ERROR: the published description differs from $SOURCE" >&2
    diff -u "$SOURCE" /tmp/hub-live.md | head -20 >&2 || true
    exit 1
fi
