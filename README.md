# Redmine Docker 实例部署模板

本仓库包含部署模板，以及已验证可用的 `plugins/` 和 `themes/` 目录，`git clone` 后可直接获得完整插件和主题。

## 首次启动

```bash
# 1. 准备环境变量（修改容器名、端口、数据库连接、REDMINE_DATA_DIR 等）
cp .env.example .env

# 2. 准备 Redmine 配置文件（必须预先创建为文件）
cp config/configuration.yml.example config/configuration.yml
# 按实际修改 SMTP 等配置

# 3. 创建运行目录
mkdir -p files plugins themes config

# 4. 启动
docker compose up -d
```

> 不要依赖 Docker 自动创建 `config/configuration.yml`：如果宿主机上该文件不存在，
> Docker 会把它创建成**目录**，导致 Redmine 无法读取配置而启动失败。

容器启动时官方 entrypoint 会自动执行：

- `bundle check || bundle install`（安装插件新增 Gem）
- `rake db:migrate`
- `rake redmine:plugins:migrate`（由 `REDMINE_PLUGINS_MIGRATE=1` 开启）
- Rails 启动时重新扫描 `plugins/` 和 `themes/`

## 多实例

复制本目录（或 `git clone` 本仓库）到新目录，修改 `.env` 中：

- `COMPOSE_PROJECT_NAME`
- `REDMINE_CONTAINER_NAME`
- `REDMINE_HTTP_PORT`
- `REDMINE_DATA_DIR`（默认 `.`，即当前实例目录；多实例建议使用独立目录）
- `REDMINE_DB_DATABASE` / `REDMINE_DB_USERNAME` / `REDMINE_DB_PASSWORD`

然后按“首次启动”步骤执行 `cp .env.example .env`、`cp config/configuration.yml.example config/configuration.yml`、`mkdir -p files`、`docker compose up -d`。

新实例示例：

```bash
git clone https://github.com/hwiwang/redmine-docker-template.git /opt/disk/redmine2
cd /opt/disk/redmine2
cp .env.example .env
cp config/configuration.yml.example config/configuration.yml
mkdir -p files
docker compose up -d
```

## Git 管理说明

- 已跟踪：`docker-compose.yml`、`.env.example`、`config/configuration.yml.example`、`README.md`、`plugins/`、`themes/`
- 不跟踪：`.env`、`config/configuration.yml`、`files/`、`backups/`、运行日志等
