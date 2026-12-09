# 环境变量配置

[English](ENVIRONMENT.md) | [中文](ENVIRONMENT.zh-CN.md)

aprsc Docker 支持通过环境变量进行配置，使得无需配置文件即可轻松运行。

镜像中编译的 aprsc 版本的所有配置项，都可以通过环境变量设置。这个对应关系记录在 [`check/env-coverage.txt`](check/env-coverage.txt) 中，并由 `make check-env-coverage`（以及 CI 的每次流水线）自动校验，因此将来升级 aprsc 时，不会出现"新功能无法通过环境变量配置"而无人发现的情况。

## 快速开始

无需任何配置即可运行（使用所有默认值）：

```bash
docker run -d -p 14580:14580 -p 14501:14501 aprsc-docker-aprsc
```

使用自定义呼号和密码运行：

```bash
docker run -d \
  -e APRSC_SERVER_ID=YOUR-CALL \
  -e APRSC_PASSCODE=12345 \
  -p 14580:14580 -p 14501:14501 \
  aprsc-docker-aprsc
```

## 配置优先级

1. **配置文件**（如果挂载到 `/etc/aprsc/aprsc.conf`）
2. **环境变量**
3. **默认值**

设置 `APRSC_FORCE_CONFIG=yes` 可以在配置文件已存在时（例如上一次容器生成的配置）强制根据环境变量重新生成。

查看生成的配置：

```bash
docker exec <容器名称> cat /etc/aprsc/aprsc.conf
```

## 可用的环境变量

默认值为 *(空)* 的变量只有在你设置时才会写入配置，否则使用 aprsc 自身的默认值。

### 服务器标识

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_SERVER_ID` | `NOCALL` | 你的业余无线电呼号（生产环境必需） |
| `APRSC_PASSCODE` | `-1` | 服务器密码（从 https://apps.magicbug.co.uk/passcode/ 获取） |
| `APRSC_MY_ADMIN` | `Docker User` | 管理员姓名 |
| `APRSC_MY_EMAIL` | `root@localhost` | 管理员邮箱 |

### 目录与日志

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_RUN_DIR` | `/var/run/aprsc` | 运行时数据目录 |
| `APRSC_LOG_ROTATE` | `10 5` | 日志轮换："兆字节 文件数量" |

### 超时与定时器

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_UPSTREAM_TIMEOUT` | `15s` | 上游服务器超时时间 |
| `APRSC_CLIENT_TIMEOUT` | `48h` | 客户端连接超时时间 |
| `APRSC_LOGIN_TIMEOUT` | *(空)* | 登录超时时间 |
| `APRSC_STATS_INTERVAL` | *(空)* | 统计间隔 |
| `APRSC_EXPIRY_INTERVAL` | *(空)* | 查重记录过期间隔 |
| `APRSC_LAST_POSITION_CACHE` | *(空)* | 最后位置缓存时间 |

### 资源限制与调优

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_MAX_CLIENTS` | `500` | 最大同时客户端数 |
| `APRSC_FILE_LIMIT` | `10000` | 最大打开文件数 |
| `APRSC_WORKER_THREADS` | *(空)* | 工作线程数（空 = 每 CPU 一个） |
| `APRSC_IBUF_SIZE` | *(空)* | 输入缓冲区大小 |
| `APRSC_OBUF_SIZE` | *(空)* | 输出缓冲区大小 |

### 监听端口

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_LISTEN_ADDR` | `::` | 监听地址（`::` = IPv4+IPv6，`0.0.0.0` = 仅 IPv4） |
| `APRSC_ENABLE_FULL_FEED` | `yes` | 启用全服务端口 |
| `APRSC_FULL_FEED_PORT` | `10152` | 全服务端口号 |
| `APRSC_FULL_FEED_NAME` | `Full feed` | 全服务端口名称 |
| `APRSC_FULL_FEED_HIDDEN` | `yes` | 在状态页面隐藏全服务端口 |
| `APRSC_FULL_FEED_MAX_CLIENTS` | *(空)* | 全服务端口客户端上限 |
| `APRSC_FULL_FEED_ACL` | *(空)* | 全服务端口的 ACL 文件 |
| `APRSC_ENABLE_IGATE` | `yes` | 启用 iGate/客户端端口 |
| `APRSC_IGATE_PORT` | `14580` | iGate/客户端端口号 |
| `APRSC_IGATE_NAME` | `Client-Defined Filters` | 客户端端口名称 |
| `APRSC_IGATE_HIDDEN` | `no` | 在状态页面隐藏客户端端口 |
| `APRSC_IGATE_FILTER` | *(空)* | 对客户端端口强制过滤器，如 `m/500` |
| `APRSC_IGATE_MAX_CLIENTS` | *(空)* | 客户端端口客户端上限 |
| `APRSC_IGATE_ACL` | *(空)* | 客户端端口 ACL 文件 |
| `APRSC_ENABLE_UDP_SUBMIT` | `yes` | 启用 UDP 数据包提交 |
| `APRSC_UDP_SUBMIT_PORT` | `8080` | UDP 提交端口号 |
| `APRSC_NO_IS2_UPGRADE` | `no` | 不向客户端提供带内 IS2 升级 |

### 客户端端口 TLS

启用 TLS 时密钥和证书都必须提供，且文件需要挂载到容器内。

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_IGATE_TLS_KEY` | *(空)* | TLS 私钥路径 |
| `APRSC_IGATE_TLS_CERT` | *(空)* | TLS 证书路径 |
| `APRSC_IGATE_TLS_CA` | *(空)* | TLS CA 证书路径 |
| `APRSC_IGATE_TLS_CRL` | *(空)* | TLS 证书吊销列表路径 |

### IS2 端口（aprsc 3.x）

IS2 是 APRS-IS 的二进制协议。上面的明文端口通过带内升级同样支持 IS2 客户端，因此这些端口是可选的。

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_ENABLE_IS2_FULL_FEED` | `no` | 启用 IS2 全服务端口 |
| `APRSC_IS2_FULL_FEED_PORT` | `10153` | IS2 全服务端口号 |
| `APRSC_ENABLE_IS2_IGATE` | `no` | 启用 IS2 客户端端口 |
| `APRSC_IS2_IGATE_PORT` | `14581` | IS2 客户端端口号 |

### 重复包端口

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_ENABLE_DUPE_FEED` | `no` | 启用 TCP 端口输出被查重丢弃的包 |
| `APRSC_DUPE_FEED_PORT` | `10154` | 重复包端口号 |
| `APRSC_ENABLE_IS2_DUPE_FEED` | `no` | 同上，使用 IS2 帧格式 |
| `APRSC_IS2_DUPE_FEED_PORT` | `10155` | IS2 重复包端口号 |

### HTTP 配置

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_HTTP_STATUS_PORT` | `14501` | HTTP 状态页面端口（健康检查会跟随该端口） |
| `APRSC_HTTP_UPLOAD_PORT` | `8080` | HTTP 位置上传端口 |
| `APRSC_HTTP_STATUS_OPTIONS` | *(空)* | 状态页面额外的 `Cache-Control` 选项 |
| `APRSC_HTTP_MAX_CLIENTS` | *(空)* | HTTP 客户端上限 |

### 上行链路配置

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_UPLINK_ENABLED` | `no` | 启用连接到上游服务器 |
| `APRSC_UPLINK_SERVER` | `rotate.aprs2.net` | 上游服务器地址 |
| `APRSC_UPLINK_PORT` | `10152` | 上游服务器端口 |
| `APRSC_UPLINK_TYPE` | `full` | 上行链路类型：`full`、`ro`（只读）或 `multiro` |
| `APRSC_UPLINK_PROTO` | `tcp` | 上行协议：`tcp`、`udp` 或 `sctp` |
| `APRSC_UPLINK_NAME` | 服务器名 | 日志和状态页面显示的上行链路名称 |
| `APRSC_UPLINK_BIND` | *(空)* | 连接前绑定的源地址 |
| `APRSC_UPLINK_IS2` | `no` | 与上游使用 IS2 协议 |
| `APRSC_UPLINK_TLS_KEY` | *(空)* | 上行链路客户端 TLS 密钥 |
| `APRSC_UPLINK_TLS_CERT` | *(空)* | 上行链路客户端证书 |
| `APRSC_UPLINK_TLS_CA` | *(空)* | 用于验证上游的 CA 证书 |
| `APRSC_UPLINK_TLS_CRL` | *(空)* | 证书吊销列表 |

### IS2 核心服务器选项（aprsc 3.x）

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_PEERGROUP` | *(空)* | 对等组配置行内容，每行一个：`名称 udp 本地:端口 对端:端口 ...` |
| `APRSC_PEERGROUP_KEY` | *(空)* | 对等组密钥，每行一个：`<编号> <密钥>` |
| `APRSC_PEERGROUP_KEY_TRANSMIT` | *(空)* | 要发送的密钥编号 |
| `APRSC_Q_PROTOCOL_ID` | *(空)* | q 构造使用的标识 |
| `APRSC_DISALLOW_OTHER_Q_PROTOCOLS` | *(空)* | 丢弃使用其他 q 构造的数据包 |
| `APRSC_DISALLOW_UNVERIFIED` | *(空)* | 丢弃未验证客户端的数据包 |
| `APRSC_IS2_RECEIVED` | *(空)* | 为 IS2 数据包添加 received 路径 |
| `APRSC_IS2_RECEIVED_ADDR` | *(空)* | received 路径中包含发送方地址 |
| `APRSC_IS2_RECEIVED_AGE_DROP` | *(空)* | 丢弃时间不合理的包 |
| `APRSC_QUIRKS_MODE` | *(空)* | 启用旧版兼容行为 |
| `APRSC_FAKE_VERSION` | *(空)* | 向客户端报告不同的版本号 |
| `APRSC_DISALLOW_LOGIN_CALL` | *(空)* | 禁止登录呼号的通配符列表（空格分隔） |
| `APRSC_DISALLOW_SOURCE_CALL` | *(空)* | 禁止源呼号的通配符列表（空格分隔） |
| `APRSC_DISALLOW_IGATE_CALL` | *(空)* | 禁止 iGate 呼号的通配符列表（空格分隔） |

### 直通配置（逃生舱）

没有对应变量的配置项，可以直接传入完整的配置行。对于变量未覆盖的 `Listen`、`Uplink`、`Peergroup` 选项，也可以用这种方式追加。

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_EXTRA_LISTEN` | *(空)* | 追加的 `Listen` 行 |
| `APRSC_EXTRA_UPLINK` | *(空)* | 追加的 `Uplink` 行 |
| `APRSC_EXTRA_CONFIG` | *(空)* | 其他配置行，追加到最后 |

### 容器行为

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `APRSC_CONFIG_FILE` | `/etc/aprsc/aprsc.conf` | 配置文件路径 |
| `APRSC_FORCE_CONFIG` | `no` | 即使配置文件已存在也重新生成 |

## 使用示例

### 最小配置

```bash
docker run -d \
  -e APRSC_SERVER_ID=N0CALL \
  -e APRSC_PASSCODE=12345 \
  -p 14580:14580 \
  -p 14501:14501 \
  aprsc-docker-aprsc
```

### 连接上游服务器

```bash
docker run -d \
  -e APRSC_SERVER_ID=N0CALL \
  -e APRSC_PASSCODE=12345 \
  -e APRSC_UPLINK_ENABLED=yes \
  -e APRSC_UPLINK_SERVER=rotate.aprs2.net \
  -e APRSC_UPLINK_PORT=10152 \
  -p 14580:14580 \
  -p 14501:14501 \
  aprsc-docker-aprsc
```

### 只读模式

```bash
docker run -d \
  -e APRSC_SERVER_ID=N0CALL \
  -e APRSC_PASSCODE=-1 \
  -e APRSC_UPLINK_ENABLED=yes \
  -e APRSC_UPLINK_TYPE=ro \
  -p 14580:14580 \
  -p 14501:14501 \
  aprsc-docker-aprsc
```

### 客户端端口强制过滤器

```bash
docker run -d \
  -e APRSC_SERVER_ID=N0CALL \
  -e APRSC_PASSCODE=12345 \
  -e APRSC_IGATE_FILTER='m/500' \
  -e APRSC_IGATE_MAX_CLIENTS=200 \
  -p 14580:14580 \
  aprsc-docker-aprsc
```

### 客户端端口启用 TLS

```bash
docker run -d \
  -e APRSC_SERVER_ID=N0CALL \
  -e APRSC_PASSCODE=12345 \
  -e APRSC_IGATE_TLS_KEY=/etc/aprsc/tls/server.key \
  -e APRSC_IGATE_TLS_CERT=/etc/aprsc/tls/server.crt \
  -v /etc/letsencrypt/live/example.com/privkey.pem:/etc/aprsc/tls/server.key:ro \
  -v /etc/letsencrypt/live/example.com/fullchain.pem:/etc/aprsc/tls/server.crt:ro \
  -p 14580:14580 \
  aprsc-docker-aprsc
```

### IS2 上行链路（aprsc 3.x）

```bash
docker run -d \
  -e APRSC_SERVER_ID=N0CALL \
  -e APRSC_PASSCODE=12345 \
  -e APRSC_UPLINK_ENABLED=yes \
  -e APRSC_UPLINK_IS2=yes \
  -e APRSC_UPLINK_PROTO=sctp \
  -p 14580:14580 \
  aprsc-docker-aprsc
```

### 自定义端口

```bash
docker run -d \
  -e APRSC_SERVER_ID=N0CALL \
  -e APRSC_PASSCODE=12345 \
  -e APRSC_IGATE_PORT=24580 \
  -e APRSC_HTTP_STATUS_PORT=24501 \
  -p 24580:24580 \
  -p 24501:24501 \
  aprsc-docker-aprsc
```

### 使用 .env 文件

1. 复制示例文件：
```bash
cp .env.example .env
```

2. 编辑 `.env` 文件设置你的配置：
```bash
vim .env
```

3. 使用 docker-compose 运行（自动加载 `.env`）：
```bash
docker-compose up -d
```

## Docker Compose 示例

```yaml
version: '3.8'

services:
  aprsc:
    image: aprsc-docker-aprsc
    environment:
      - APRSC_SERVER_ID=N0CALL
      - APRSC_PASSCODE=12345
      - APRSC_MY_ADMIN=你的名字
      - APRSC_MY_EMAIL=you@example.com
      - APRSC_UPLINK_ENABLED=yes
    ports:
      - "14580:14580"
      - "14501:14501"
    volumes:
      - ./logs:/var/log/aprsc
    restart: unless-stopped
```

## 查看生成的配置

```bash
docker exec <容器名称> cat /etc/aprsc/aprsc.conf
```

## 警告信息

使用默认值时，你会看到警告信息：

```
WARNING: Using default callsign 'NOCALL'
Please set APRSC_SERVER_ID environment variable to your callsign

WARNING: Using invalid passcode
Please set APRSC_PASSCODE environment variable
Generate at: https://apps.magicbug.co.uk/passcode/
```

这些是提醒你为生产环境正确配置服务器的信息。

## 混合配置方法

你可以结合使用配置文件和环境变量：

1. **挂载部分配置文件** 包含基本设置
2. **使用环境变量覆盖特定值**
3. **配置文件优先于环境变量**

示例：
```bash
docker run -d \
  -v ./aprsc.conf:/etc/aprsc/aprsc.conf:ro \
  -e APRSC_UPLINK_ENABLED=yes \
  -p 14580:14580 \
  aprsc-docker-aprsc
```

在这种情况下，将使用挂载的 `aprsc.conf`，环境变量将被忽略。

## aprsc 升级时的检查

镜像重建到新的 aprsc 版本后，请运行：

```bash
make check-env-coverage           # 每个 aprsc 选项都还有对应的环境变量吗？
make build && make check-config   # 生成的配置还能被 aprsc 正常解析吗？
```

这两项检查也在 CI 中运行；当上游新增了指令、Listen 端口类型、Listen 选项或 Uplink 选项而没有对应环境变量时，覆盖率检查会让流水线失败。
