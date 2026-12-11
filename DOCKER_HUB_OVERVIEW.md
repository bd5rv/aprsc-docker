# aprsc - APRS-IS Server in Docker

[![Docker Hub](https://img.shields.io/docker/v/bd5rv/aprsc?label=docker%20hub&logo=docker&logoColor=white)](https://hub.docker.com/r/bd5rv/aprsc)
[![Docker Pulls](https://img.shields.io/docker/pulls/bd5rv/aprsc?logo=docker&logoColor=white)](https://hub.docker.com/r/bd5rv/aprsc)
[![Docker Image Size](https://img.shields.io/docker/image-size/bd5rv/aprsc/latest?logo=docker&logoColor=white)](https://hub.docker.com/r/bd5rv/aprsc)
[![Multi-arch](https://img.shields.io/badge/amd64%20%7C%20arm64%20%7C%20armv7-blue?logo=linux&logoColor=white)](https://github.com/bd5rv/aprsc-docker/blob/main/MULTI_ARCH.md)
[![IS2 ready](https://img.shields.io/badge/IS2-ready-6f42c1)](https://github.com/bd5rv/aprsc-docker/blob/main/ENVIRONMENT.md#is2-ports-aprsc-3x)
[![MIT license](https://img.shields.io/badge/license-MIT-green?logo=opensourceinitiative&logoColor=white)](https://github.com/bd5rv/aprsc-docker/blob/main/LICENSE)
[![GitHub](https://img.shields.io/badge/github-aprsc--docker-blue?logo=github&logoColor=white)](https://github.com/bd5rv/aprsc-docker)

Lightweight, production-ready Docker image for [aprsc](https://github.com/hessu/aprsc) - a high-performance APRS-IS (Automatic Packet Reporting System - Internet Service) server.

## ✨ Features

- **🪶 Ultra-compact**: Only **5.3 MB** download (11.7 MB uncompressed)
- **🏗️ Multi-architecture**: Native support for **AMD64, ARM64, and ARMv7** (Raspberry Pi ready!)
- **⚡ Zero-configuration**: Run without config files using environment variables
- **🔒 Secure**: Runs as non-root user with minimal Alpine Linux base
- **🌐 Complete**: Full APRS-IS server with web monitoring interface
- **🔀 IS2 ready**: Binary IS2 (Protocol Buffers) protocol from aprsc 3.x - in-band upgrade on the standard ports, no extra configuration needed, plus optional dedicated IS2-only listeners (ports 10153/14581)
- **📊 Production-ready**: Health checks, resource limits, and proper signal handling
- **🔧 Flexible**: Support for both environment variables and configuration files

## 🚀 Quick Start

### Run with defaults

```bash
docker run -d \
  -p 14580:14580 \
  -p 14501:14501 \
  bd5rv/aprsc:latest
```

Access web interface at **http://localhost:14501/**

### Run with custom callsign

```bash
docker run -d \
  -e APRSC_SERVER_ID=YOUR-CALL \
  -e APRSC_PASSCODE=12345 \
  -e APRSC_UPLINK_ENABLED=yes \
  -p 14580:14580 \
  -p 14501:14501 \
  bd5rv/aprsc:latest
```

Get your passcode at: https://apps.magicbug.co.uk/passcode/

## 📦 Available Tags

- `latest` - Latest stable release
- `3.0.2-g50353cb` - Specific version with git hash
- `3.0.2` - Semantic version
- `3.0` - Major.minor version
- `3` - Major version

## 🏗️ Multi-Architecture Support

This image supports multiple CPU architectures with **automatic platform detection**:

| Architecture | Platform | Devices |
|--------------|----------|---------|
| **AMD64** | `linux/amd64` | Intel/AMD servers, desktops, laptops |
| **ARM64** | `linux/arm64` | Raspberry Pi 4/5, ARM servers, Apple Silicon |
| **ARMv7** | `linux/arm/v7` | Raspberry Pi 2/3, older ARM devices |

### Automatic Detection

Docker automatically selects the correct architecture for your device:

```bash
# On x86-64 server - pulls AMD64 image
docker pull bd5rv/aprsc:latest

# On Raspberry Pi 4 - pulls ARM64 image automatically
docker pull bd5rv/aprsc:latest

# On Raspberry Pi 3 - pulls ARMv7 image automatically
docker pull bd5rv/aprsc:latest
```

### Raspberry Pi Quick Start

Perfect for APRS iGate on Raspberry Pi:

```bash
docker run -d \
  -e APRSC_SERVER_ID=YOUR-CALL \
  -e APRSC_PASSCODE=12345 \
  -e APRSC_UPLINK_ENABLED=yes \
  -p 14580:14580 \
  -p 14501:14501 \
  --restart unless-stopped \
  bd5rv/aprsc:latest

# Verify architecture
docker exec <container> uname -m
# Raspberry Pi 4/5: aarch64 (ARM64)
# Raspberry Pi 2/3: armv7l (ARMv7)
```

**See**: [Multi-Architecture Guide](https://github.com/bd5rv/aprsc-docker/blob/main/MULTI_ARCH.md)

## 🔧 Configuration

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `APRSC_SERVER_ID` | `NOCALL` | Your amateur radio callsign |
| `APRSC_PASSCODE` | `-1` | Server passcode (read-only with -1) |
| `APRSC_MY_ADMIN` | `Docker User` | Administrator name |
| `APRSC_MY_EMAIL` | `root@localhost` | Administrator email |
| `APRSC_UPLINK_ENABLED` | `no` | Enable upstream APRS-IS connection |
| `APRSC_UPLINK_SERVER` | `rotate.aprs2.net` | Upstream server address |
| `APRSC_IGATE_PORT` | `14580` | Client port |
| `APRSC_HTTP_STATUS_PORT` | `14501` | Web monitoring port |
| `APRSC_ENABLE_IS2_FULL_FEED` | `no` | Add an IS2-only full feed listener (port 10153) |
| `APRSC_ENABLE_IS2_IGATE` | `no` | Add an IS2-only client listener (port 14581) |
| `APRSC_NO_IS2_UPGRADE` | `no` | Stop offering the in-band IS2 upgrade |
| `APRSC_UPLINK_IS2` | `no` | Speak IS2 to the upstream server |

**See full list**: [Environment Variables Guide](https://github.com/bd5rv/aprsc-docker/blob/main/ENVIRONMENT.md)

### Using Configuration File

```bash
docker run -d \
  -v ./aprsc.conf:/etc/aprsc/aprsc.conf:ro \
  -p 14580:14580 \
  -p 14501:14501 \
  bd5rv/aprsc:latest
```

## 🌐 Ports

| Port | Protocol | Purpose |
|------|----------|---------|
| 14580 | TCP/UDP | APRS-IS client port (filtered) |
| 10152 | TCP/UDP | Full feed port (unfiltered) |
| 8080 | UDP | UDP packet submission |
| 8080 | TCP | HTTP position upload |
| 14501 | TCP | Web status monitoring |
| 10153 | TCP | IS2 full feed (optional, `APRSC_ENABLE_IS2_FULL_FEED=yes`) |
| 14581 | TCP | IS2 client port (optional, `APRSC_ENABLE_IS2_IGATE=yes`) |

## 🔀 IS2 Support

aprsc 3.x speaks **IS2**, the Protocol-Buffers based APRS-IS protocol, and this image is built with it (`--version` reports `is2` in the build features).

**Nothing to configure for normal use.** The plaintext client (14580) and full feed (10152) ports offer an **in-band upgrade** to IS2, so an IS2-only peer can connect to those ports and switch protocol on the same connection.

Dedicated IS2-only listeners are optional and **off by default**. They are useful when you want a port that accepts nothing but IS2 (for example to give peer servers a stable endpoint without the upgrade handshake):

```bash
docker run -d \
  -e APRSC_SERVER_ID=YOUR-CALL \
  -e APRSC_PASSCODE=12345 \
  -e APRSC_ENABLE_IS2_FULL_FEED=yes \
  -e APRSC_ENABLE_IS2_IGATE=yes \
  -p 14580:14580 \
  -p 10152:10152 \
  -p 10153:10153 \
  -p 14581:14581 \
  -p 14501:14501 \
  bd5rv/aprsc:latest
```

| Variable | Default | Purpose |
|----------|---------|---------|
| `APRSC_ENABLE_IS2_FULL_FEED` | `no` | IS2 full feed listener (`APRSC_IS2_FULL_FEED_PORT`, default 10153) |
| `APRSC_ENABLE_IS2_IGATE` | `no` | IS2 client listener (`APRSC_IS2_IGATE_PORT`, default 14581) |
| `APRSC_ENABLE_IS2_DUPE_FEED` | `no` | IS2 duplicate feed listener (`APRSC_IS2_DUPE_FEED_PORT`, default 10155) |
| `APRSC_NO_IS2_UPGRADE` | `no` | Do not offer the in-band upgrade on the plaintext ports |
| `APRSC_UPLINK_IS2` | `no` | Use IS2 towards the upstream server |
| `APRSC_UPLINK_PROTO` | `tcp` | Uplink transport: `tcp`, `udp` or `sctp` |

Equivalent `aprsc.conf` when you mount your own configuration:

```conf
# Optional IS2-only listeners (the plaintext ports above also accept IS2)
Listen "IS2 Full feed"              is2fullfeed tcp :: 10153
Listen "IS2 Client-Defined Filters" is2igate    tcp :: 14581
```

## 🐳 Docker Compose Example

```yaml
version: '3.8'

services:
  aprsc:
    image: bd5rv/aprsc:latest
    container_name: aprsc
    restart: unless-stopped
    environment:
      - APRSC_SERVER_ID=YOUR-CALL
      - APRSC_PASSCODE=12345
      - APRSC_MY_ADMIN=Your Name
      - APRSC_MY_EMAIL=you@example.com
      - APRSC_UPLINK_ENABLED=yes
      - APRSC_UPLINK_SERVER=rotate.aprs2.net
      # Optional dedicated IS2 listeners: enable if you want IS2-only ports
      # - APRSC_ENABLE_IS2_FULL_FEED=yes   # requires publishing 10153
      # - APRSC_ENABLE_IS2_IGATE=yes       # requires publishing 14581
    ports:
      - "14580:14580"
      - "10152:10152"
      - "10153:10153"   # IS2 full feed, only with APRSC_ENABLE_IS2_FULL_FEED=yes
      - "14581:14581"   # IS2 client port, only with APRSC_ENABLE_IS2_IGATE=yes
      - "14501:14501"
    volumes:
      - ./logs:/var/log/aprsc
      - aprsc-data:/var/run/aprsc/data
    # The health check comes from the image and follows
    # APRSC_HTTP_STATUS_PORT (default 14501).

volumes:
  aprsc-data:
```

## 🔗 Connecting to APRS-IS Network

### Read-Only Mode (No Authentication)

```bash
docker run -d \
  -e APRSC_UPLINK_ENABLED=yes \
  -e APRSC_UPLINK_TYPE=ro \
  -p 14580:14580 \
  -p 14501:14501 \
  bd5rv/aprsc:latest
```

### Full Access Mode (With Authentication)

```bash
docker run -d \
  -e APRSC_SERVER_ID=N0CALL \
  -e APRSC_PASSCODE=12345 \
  -e APRSC_UPLINK_ENABLED=yes \
  -e APRSC_UPLINK_TYPE=full \
  -e APRSC_UPLINK_SERVER=asia.aprs2.net \
  -p 14580:14580 \
  -p 14501:14501 \
  bd5rv/aprsc:latest
```

### Available Upstream Servers

- `rotate.aprs2.net` - Global round-robin (recommended)
- `asia.aprs2.net` - Asia region
- `euro.aprs2.net` - Europe region
- `noam.aprs2.net` - North America region

## 🧪 Testing Connection

Test with telnet:

```bash
telnet localhost 14580
```

Then login:
```
user TEST pass -1 vers test 1.0
```

You should see APRS packets streaming immediately.

**See**: [Testing Guide](https://github.com/bd5rv/aprsc-docker/blob/main/TESTING.md)

## 📊 Monitoring

### Web Interface

Open **http://localhost:14501/** in your browser to see:
- Server runtime status
- Connected clients list
- Traffic statistics
- Uplink status

### JSON API

```bash
curl http://localhost:14501/status.json
```

### Health Check

```bash
docker ps
# Look for "(healthy)" in STATUS column
```

## 🎯 Use Cases

- **APRS iGate**: Receive RF packets and gate to APRS-IS
- **APRS Server**: Provide filtered feeds to APRS clients
- **APRS Hub**: Central hub for local APRS network
- **Testing/Development**: Test APRS applications locally
- **Read-Only Feed**: Monitor APRS traffic without transmitting

## 💻 System Requirements

**Minimal:**
- CPU: 0.5 cores
- RAM: 128 MB
- Disk: ~15 MB

**Supported Platforms:**
- **x86-64** (AMD64) - Intel/AMD servers and desktops
- **ARM64** (aarch64) - Raspberry Pi 4/5, ARM servers, Apple Silicon
- **ARMv7** (armv7l) - Raspberry Pi 2/3, older ARM devices

**All platforms tested and production-ready!**

## 📚 Documentation

- **GitHub Repository**: https://github.com/bd5rv/aprsc-docker
- **Multi-Architecture Guide**: https://github.com/bd5rv/aprsc-docker/blob/main/MULTI_ARCH.md
- **Environment Variables**: https://github.com/bd5rv/aprsc-docker/blob/main/ENVIRONMENT.md
- **Testing Guide**: https://github.com/bd5rv/aprsc-docker/blob/main/TESTING.md
- **aprsc Official**: http://he.fi/aprsc/
- **APRS-IS Network**: http://www.aprs-is.net/

## ⚠️ Important Notes

### Default Configuration Warning

When running with default settings, you'll see:

```
WARNING: Using default callsign 'NOCALL'
WARNING: Using invalid passcode
```

This is normal for testing. For production use, set `APRSC_SERVER_ID` and `APRSC_PASSCODE`.

### POSIX Capabilities Warning

You may see:

```
aprsc: Failed to apply initial POSIX capabilities: Operation not permitted
```

This is **normal and can be safely ignored**. The container still works perfectly. See [FAQ](https://github.com/bd5rv/aprsc-docker#troubleshooting) for details.

## 🛠️ Troubleshooting

### No data received?

1. Check uplink is enabled: `APRSC_UPLINK_ENABLED=yes`
2. Verify uplink connection: `curl http://localhost:14501/status.json | jq '.uplinks'`
3. Check logs: `docker logs <container-name>`

### Web interface shows 404?

1. Ensure port 14501 is exposed
2. Check health status: `docker ps`
3. Verify with: `curl http://localhost:14501/`

### Port conflicts?

Change host port mapping:
```bash
docker run -p 24580:14580 ...
```

## 📄 License

- **aprsc**: Licensed under its original license
- **Docker configuration**: MIT License

## 🤝 Contributing

Issues and Pull Requests welcome at: https://github.com/bd5rv/aprsc-docker

## 🏷️ Version Information

This image is based on:
- **aprsc**: v3.0.2-g50353cb
- **Alpine Linux**: 3.25
- **Image Size**: 11.7 MB (uncompressed)

---

**Built with ❤️ for the Amateur Radio community**

*For detailed documentation, visit the [GitHub repository](https://github.com/bd5rv/aprsc-docker)*

Enjoy! 73!
de BD5RV
