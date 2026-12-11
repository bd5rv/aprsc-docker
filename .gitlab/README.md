# GitLab CI/CD 配置说明

本目录包含 GitLab CI/CD 所需的脚本和配置文件。

## 目录结构

```
.gitlab/
├── scripts/
│   ├── detect-upstream.sh       # 检测上游 hessu/aprsc 更新（对比已发布镜像的标签）
│   ├── build-needed.sh          # 判断本次流水线是否需要构建/发布
│   ├── update-dockerhub-description.sh  # 发布并校验 Docker Hub 介绍
│   ├── test-container.sh        # 基础容器测试
│   ├── test-aprs-is.sh          # APRS-IS 连接测试
│   ├── test-web.sh              # Web 界面测试
│   ├── test-env-config.sh       # 生成配置的解析测试（aprsc -y）
│   └── sync-to-github.sh        # 同步代码到 GitHub
├── build-flags.env              # 构建标志（自动生成，见 .gitignore）
└── upstream-commit-info.txt     # 上游提交信息（自动生成）
```

## 脚本说明

### detect-upstream.sh
检测上游 hessu/aprsc 仓库是否有新的提交。

判断依据不是本地状态文件（容易丢失或过期），而是**镜像本身**：每次构建都会把上游 commit 写进镜像的 `org.opencontainers.image.revision` 标签，本脚本通过 Docker Hub registry API 读回 `bd5rv/aprsc:latest` 中 amd64 镜像的该标签，与上游 HEAD 比较。
- 输入：无
- 输出：`build-flags.env`（`UPSTREAM_CHANGED`、`UPSTREAM_SHA`）
- 任何异常（无镜像、无标签、registry 报错）都按"已变更"处理，保证构建而不是永不构建

### build-needed.sh
汇总判断本次流水线是否需要构建并发布镜像，`build-multiarch` 与 `push-to-dockerhub` 都调用它。
- 上游 aprsc 变更 → 需要
- 本仓库镜像输入变更（`Dockerfile`、`entrypoint.sh`、`check/`、`.dockerignore`）→ 需要
- `FORCE_BUILD=true` → 需要
- 其余（例如只改 README 或 CI 配置）→ 跳过构建，也**不重新发布 `latest`**

它由 `build-needed` 作业（alpine，无 dind/QEMU，十几秒）执行，结果通过 dotenv 产物传给后续作业：
`build-multiarch`、4 个 `test-*`、`push-to-dockerhub` 都会**在做任何重活之前**先看 `BUILD_NEEDED`，为 false 就立刻退出。
这样纯文档提交的流水线只有 lint/detect/build-needed/description/sync 真正干活。

### test-container.sh
测试容器基础功能。
- 检查进程运行
- 验证版本
- 检查配置文件
- 验证端口监听

### test-aprs-is.sh
测试 APRS-IS 核心功能。
- 测试 uplink 连接
- 测试客户端登录
- 验证数据接收

### test-web.sh
测试 Web 监控界面。
- HTTP 状态页
- JSON API
- 关键数据字段验证

### test-env-config.sh
用镜像中的 aprsc 二进制解析 entrypoint.sh 从环境变量生成的配置（`aprsc -c ... -y`）。
- 覆盖默认值、全部监听端口、端口选项、调优项、IS2 上行链路、自定义端口与直通配置
- 能发现指令名拼写错误等静态检查看不到的问题

### sync-to-github.sh
同步代码到 GitHub 镜像仓库。
- 推送所有分支
- 推送所有标签
- 验证同步成功

## CI/CD 工作流

完整的 Pipeline 包含 6 个阶段：

1. **lint** - 环境变量覆盖率检查（`check/check-env-coverage.sh`）
2. **detect** - 检测上游更新
3. **build** - 构建多架构镜像
4. **test** - 运行完整测试套件
5. **push** - 推送到 Docker Hub
6. **sync** - 同步到 GitHub

详见根目录的 `.gitlab-ci.yml` 文件。
