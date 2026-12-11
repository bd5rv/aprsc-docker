# Badges

Static SVG badges used at the top of `README.md`, `README.zh-CN.md` and the
Docker Hub description (`DOCKER_HUB_OVERVIEW.md`). They are served from GitHub
raw, e.g. `https://raw.githubusercontent.com/bd5rv/aprsc-docker/main/badges/docker-hub.svg`.

## Why not shields.io

`img.shields.io` is unreachable on this network (DNS returns `::`). GitHub still
shows shields badges because it proxies every image through
`camo.githubusercontent.com`, but **Docker Hub loads images directly**, so on
the Docker Hub page all shields badges rendered as broken images.

Keeping the badges as files in this repository removes the third party
entirely: no DNS block, no rate limits, no query-string handling by whoever
renders the markdown.

## Files

| File | Badge | Link target |
|------|-------|-------------|
| `docker-hub.svg` | `docker hub` with the Docker mark | Docker Hub repository |
| `multi-arch.svg` | `amd64 arm64 armv7` | `MULTI_ARCH.md` |
| `is2-ready.svg` | `IS2 ready` | env var docs, IS2 section |
| `license-mit.svg` | `MIT license` with the OSI mark | `LICENSE` |
| `github.svg` | `aprsc-docker` with the GitHub mark | GitHub mirror |

The icons are the Simple Icons paths (CC0), embedded inline as white paths on
the badge background.

## Changing them

The text width is measured with the font the badge declares (DejaVu Sans Bold
11px) and baked into the SVG both as the badge width and as `textLength`, so
the same file renders identically in browsers, rsvg, and image proxies:

```bash
# measure a string (needs a container with the font)
convert -density 72 -font DejaVu-Sans-Bold -pointsize 11 label:"docker hub" -format "%w\n" info:

# preview the badges as PNGs
rsvg-convert -z 3 badges/docker-hub.svg -o /tmp/docker-hub.png
```

Layout: height 20, corner radius 3, 8px left padding, 14px icon, 5px gap,
8px right padding, text baseline y=14.
