#!/bin/bash
# Detect whether upstream aprsc has changed since the image was last published.
#
# The reference point is the image itself: every build stamps the upstream
# commit into the image as the org.opencontainers.image.revision label, and
# this script reads that label back from Docker Hub. There is no state file to
# get lost or stale, and "already published" is a fact rather than a guess.
#
# Output: .gitlab/build-flags.env with UPSTREAM_CHANGED and UPSTREAM_SHA.
# Anything unexpected (no published image, missing label, registry error) is
# treated as "changed" so a build always happens rather than never.

set -e

UPSTREAM_REPO="${UPSTREAM_REPO:-https://github.com/hessu/aprsc.git}"
UPSTREAM_REF="${UPSTREAM_REF:-main}"
DOCKERHUB_IMAGE="${DOCKERHUB_IMAGE:-bd5rv/aprsc}"
BUILD_FLAGS_FILE="${BUILD_FLAGS_FILE:-.gitlab/build-flags.env}"

echo "=========================================="
echo "Detecting Upstream Changes"
echo "=========================================="

# --- 1. latest upstream commit ---------------------------------------------
echo "Cloning upstream repository..."
rm -rf /tmp/aprsc-upstream
git clone --depth=1 --branch "$UPSTREAM_REF" "$UPSTREAM_REPO" /tmp/aprsc-upstream

LATEST_SHA=$(git -C /tmp/aprsc-upstream rev-parse HEAD)
COMMIT_DATE=$(git -C /tmp/aprsc-upstream log -1 --format='%ai')
COMMIT_AUTHOR=$(git -C /tmp/aprsc-upstream log -1 --format='%an')
COMMIT_MESSAGE=$(git -C /tmp/aprsc-upstream log -1 --format='%s')

echo "Latest upstream SHA: $LATEST_SHA"
echo "Commit Date: $COMMIT_DATE"
echo "Author: $COMMIT_AUTHOR"
echo "Message: $COMMIT_MESSAGE"

# --- 2. revision of the currently published image --------------------------
# Read the org.opencontainers.image.revision label of the linux/amd64 image
# behind the :latest tag, straight from the Docker Hub registry.
published_revision() {
    local repo="$1" tag="$2" token index digest manifest config blob

    token=$(curl -fsS "https://auth.docker.io/token?service=registry.docker.io&scope=repository:${repo}:pull" \
        | jq -r '.token // empty') || return 1
    [ -n "$token" ] || return 1

    index=$(curl -fsS \
        -H "Authorization: Bearer $token" \
        -H "Accept: application/vnd.oci.image.index.v1+json,application/vnd.docker.distribution.manifest.list.v2+json" \
        "https://registry-1.docker.io/v2/${repo}/manifests/${tag}") || return 1

    digest=$(printf '%s' "$index" | jq -r '
        .manifests[]?
        | select(.platform.os == "linux" and .platform.architecture == "amd64")
        | .digest' | head -1)
    [ -n "$digest" ] || return 1

    manifest=$(curl -fsS \
        -H "Authorization: Bearer $token" \
        -H "Accept: application/vnd.oci.image.manifest.v1+json,application/vnd.docker.distribution.manifest.v2+json" \
        "https://registry-1.docker.io/v2/${repo}/manifests/${digest}") || return 1

    config=$(printf '%s' "$manifest" | jq -r '.config.digest // empty')
    [ -n "$config" ] || return 1

    blob=$(curl -fsSL -H "Authorization: Bearer $token" \
        "https://registry-1.docker.io/v2/${repo}/blobs/${config}") || return 1

    printf '%s' "$blob" | jq -r '.config.Labels["org.opencontainers.image.revision"] // empty'
}

IMAGE_REPO="${DOCKERHUB_IMAGE#*/}"          # "bd5rv/aprsc" -> "aprsc"
IMAGE_ORG="${DOCKERHUB_IMAGE%%/*}"          # "bd5rv"
REGISTRY_REPO="${IMAGE_ORG}/${IMAGE_REPO}"

echo ""
echo "Checking published image label (${REGISTRY_REPO}:latest)..."
PUBLISHED_SHA=$(published_revision "$REGISTRY_REPO" latest || true)
if [ -n "$PUBLISHED_SHA" ]; then
    echo "Published revision: $PUBLISHED_SHA"
else
    echo "Published revision: unknown (no image or no revision label)"
fi

# --- 3. decide --------------------------------------------------------------
if [ "${FORCE_BUILD:-false}" = "true" ]; then
    echo ""
    echo "✓ FORCE_BUILD=true - build needed"
    UPSTREAM_CHANGED=true
elif [ "$LATEST_SHA" != "$PUBLISHED_SHA" ]; then
    echo ""
    echo "✓ UPSTREAM CHANGED - build needed"
    echo "  Published: ${PUBLISHED_SHA:-none}"
    echo "  Latest:    $LATEST_SHA"
    UPSTREAM_CHANGED=true
else
    echo ""
    echo "○ Upstream unchanged since the published image - no build needed"
    echo "  Both at: $LATEST_SHA"
    UPSTREAM_CHANGED=false
fi

# --- 4. write flags ---------------------------------------------------------
cat > "$BUILD_FLAGS_FILE" <<EOF
UPSTREAM_CHANGED=$UPSTREAM_CHANGED
UPSTREAM_SHA=$LATEST_SHA
EOF

cat > .gitlab/upstream-commit-info.txt <<EOF
Upstream commit: $LATEST_SHA
Date: $COMMIT_DATE
Author: $COMMIT_AUTHOR
Message: $COMMIT_MESSAGE
Published revision: ${PUBLISHED_SHA:-unknown}
EOF

# Always exit successfully (the pipeline decides what to build)
exit 0
