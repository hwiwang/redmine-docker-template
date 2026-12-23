# Redmine Docker 实例部署模板

## 首次启动

```bash
cp .env.example .env
# 编辑 .env：容器名、端口、数据库连接、REDMINE_DATA_DIR 等
./bootstrap.sh
docker compose up -d
```

`bootstrap.sh` 会创建 `files/`、`plugins/`、`themes/`、`config/` 以及 `config/configuration.yml`。
不要依赖 Docker 自动创建 `config/configuration.yml`：缺失时 Docker 会把它创建成目录，导致 Redmine 启动失败。

## 多实例

复制本目录（或用 git 部署本模板）到新目录，修改 `.env` 中：

- `COMPOSE_PROJECT_NAME`
- `REDMINE_CONTAINER_NAME`
- `REDMINE_HTTP_PORT`
- `REDMINE_DATA_DIR`（可指向独立数据目录）
- `REDMINE_DB_DATABASE` / `REDMINE_DB_USERNAME` / `REDMINE_DB_PASSWORD`

然后执行 `./bootstrap.sh && docker compose up -d`。

## Git 管理说明

本仓库包含部署模板以及已验证可用的 `plugins/`、`themes/` 目录内容，`git clone` 后可直接获得完整插件和主题：

- 已跟踪：`docker-compose.yml`、`.env.example`、`bootstrap.sh`、`config/configuration.yml.example`、`README.md`、`plugins/`、`themes/`
- 不跟踪：`.env`、`config/configuration.yml`、`files/`、`backups/`、运行日志等

新实例：

```bash
git clone <repo> redmine2
cd redmine2
cp .env.example .env   # 修改实例名、端口、DB 配置
./bootstrap.sh
docker compose up -d
```
