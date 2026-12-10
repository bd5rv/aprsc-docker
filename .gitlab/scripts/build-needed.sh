#!/bin/sh
# Decide whether this pipeline has to build (and publish) the image.
#
# Prints "true" or "false" on stdout and the reasons on stderr. Used by both
# build-multiarch and push-to-dockerhub so that a commit which changes neither
# upstream aprsc nor the image inputs (a README fix, for example) does not
# rebuild three architectures and republish :latest.
#
# Inputs:
#   .gitlab/build-flags.env  UPSTREAM_CHANGED / UPSTREAM_SHA from detect-upstream.sh
#   $FORCE_BUILD             "true" forces a build
#   $CI_COMMIT_BEFORE_SHA    base commit for the image-input diff
#
# A missing flags file means we can not prove the image is current, so the
# answer is "true" (build).

set -eu

FLAGS="${BUILD_FLAGS_FILE:-.gitlab/build-flags.env}"
IMAGE_INPUTS="Dockerfile entrypoint.sh check .dockerignore"
needed=false

if [ "${FORCE_BUILD:-false}" = "true" ]; then
    echo "reason: FORCE_BUILD=true" >&2
    needed=true
fi

if [ -f "$FLAGS" ]; then
    if grep -q '^UPSTREAM_CHANGED=true$' "$FLAGS"; then
        echo "reason: upstream aprsc changed ($(grep '^UPSTREAM_SHA=' "$FLAGS" | cut -d= -f2))" >&2
        needed=true
    fi
else
    echo "reason: no $FLAGS (cannot prove the published image is current)" >&2
    needed=true
fi

if [ "$needed" = false ] && [ -n "${CI_COMMIT_BEFORE_SHA:-}" ] &&
   git rev-parse --verify -q "${CI_COMMIT_BEFORE_SHA}^{commit}" >/dev/null 2>&1; then
    # shellcheck disable=SC2086  # IMAGE_INPUTS is a list of pathspecs
    changed=$(git diff --name-only "$CI_COMMIT_BEFORE_SHA" "${CI_COMMIT_SHA:-HEAD}" \
        -- $IMAGE_INPUTS 2>/dev/null || true)
    if [ -n "$changed" ]; then
        echo "reason: image inputs changed in this commit:" >&2
        printf '%s\n' "$changed" | sed 's/^/  /' >&2
        needed=true
    fi
fi

printf '%s\n' "$needed"
