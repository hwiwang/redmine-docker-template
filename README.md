# Redmine Docker 实例部署模板

本仓库包含部署模板，以及已验证可用的 `plugins/` 和 `themes/` 目录，`git clone` 后可直接获得完整插件和主题。

## 首次启动（新实例）

### 1. 准备实例目录和环境变量

```bash
git clone https://github.com/hwiwang/redmine-docker-template.git /opt/disk/redmine2
cd /opt/disk/redmine2
cp .env.example .env
```

编辑 `.env`，**多实例必须修改**：

- `COMPOSE_PROJECT_NAME`：Compose 项目名/网络名（例如 `redmine2`）
- `REDMINE_CONTAINER_NAME`：容器名（例如 `redmine2`）
- `REDMINE_HTTP_PORT`：宿主机端口（例如 `3001`，不能与现有实例冲突）
- `REDMINE_DATA_DIR`：数据根目录，默认 `.`
- `REDMINE_DB_DATABASE` / `REDMINE_DB_USERNAME` / `REDMINE_DB_PASSWORD`：独立数据库和账号
- `REDMINE_PLUGINS_MIGRATE=1`：启动时自动执行插件迁移

> 如果沿用默认的 `redmine` / `3000`，会与已有实例冲突，甚至替换掉同名 `redmine` 容器。

### 2. 创建 MySQL 数据库和用户

Redmine 容器通过 Docker 网桥访问宿主机 MySQL，MySQL 用户的 host 必须是 `%`（仅 `localhost`/`127.0.0.1` 会导致 `Access denied for user 'xxx'@'172.x.x.x'`）：

```sql
CREATE DATABASE redmine2 CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'redmine2'@'%' IDENTIFIED BY 'your-password';
GRANT ALL PRIVILEGES ON redmine2.* TO 'redmine2'@'%';
FLUSH PRIVILEGES;
```

### 3. 准备配置文件和目录

```bash
cp config/configuration.yml.example config/configuration.yml
# 按实际修改 SMTP 等配置
mkdir -p files plugins themes config
```

> 不要依赖 Docker 自动创建 `config/configuration.yml`：如果宿主机上该文件不存在，
> Docker 会把它创建成**目录**，导致 Redmine 无法读取配置而启动失败。

### 4. 启动

```bash
docker compose up -d
docker compose logs -f redmine
```

容器启动时官方 entrypoint 会自动执行：

- `bundle check || bundle install`（安装插件新增 Gem）
- `rake db:migrate`
- `rake redmine:plugins:migrate`（由 `REDMINE_PLUGINS_MIGRATE=1` 开启）
- Rails 启动时重新扫描 `plugins/` 和 `themes/`

### 5. 初始化新数据库默认数据

如果是全新空数据库，首次启动后还需加载默认数据（状态、跟踪标签、角色权限、管理员账号等）：

```bash
docker compose exec -T redmine bundle exec rake redmine:load_default_data \
  RAILS_ENV=production REDMINE_LANG=zh
```

默认管理员账号：`admin / admin`，登录后请立即修改密码。

## 现有实例说明

当前 `/opt/disk/redmine` 是已有实例：容器 `redmine`、端口 `3000`，数据库 `redminetest`。
仓库里的 `docker-compose.yml` 未设置 `.env` 时默认保持 `redmine` / `3000`，但仍建议已有实例也创建自己的 `.env` 明确配置，避免误操作。

## Git 管理说明

- 已跟踪：`docker-compose.yml`、`.env.example`、`config/configuration.yml.example`、`README.md`、`plugins/`、`themes/`
- 不跟踪：`.env`、`config/configuration.yml`、`files/`、`backups/`、运行日志等
