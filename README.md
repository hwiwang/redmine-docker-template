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

## 内置插件清单（共 15 个）

### 自研插件（3 个）

| 目录 / 插件名称 | 功能简介 | 版本 | 作者 / 维护者 | 项目地址 |
| --- | --- | --- | --- | --- |
| `redmine_cf_image_preview`<br>Redmine Custom Field Image Preview | 将「文件」类型自定义字段图片渲染为缩略图预览，内置零依赖 Lightbox 灯箱支持多图切换与 PDF（Blob URL）内嵌预览，并支持底部附件区缩略图灯箱 | `1.1.1` | hwiwang | [hwiwang/redmine_cf_image_preview](https://github.com/hwiwang/redmine_cf_image_preview) |
| `redmine_config_sync`<br>Redmine Config Sync | 后台配置一键导出/导入（覆盖枚举值、问题状态、跟踪标签、角色权限、用户组、自定义属性、工作流程 7 大模块），支持跨 Redmine 5/6/7 自然键匹配、事务级 Dry-Run 预检与 Base + Overlay 合并导入 | `1.0.0` | hwiwang | [hwiwang/redmine_config_sync](https://github.com/hwiwang/redmine_config_sync) |
| `redmine_engineering_report`<br>Redmine Engineering Report Exporter | 将筛选后的问题（含自定义字段与现场照片）一键导出为 Excel / Word / PDF 工程报告，提供列表页、详情页与右键菜单入口及全局/项目级自定义模板管理 | `2.0.0` | hwiwang | [hwiwang/redmine-report-generator](https://github.com/hwiwang/redmine-report-generator) |

### 二次开发 / 适配维护 Fork（5 个）

| 目录 / 插件名称 | 功能简介 | 版本 | 作者 / 维护者 | 项目地址 |
| --- | --- | --- | --- | --- |
| `custom_field_sql`<br>Redmine SQL Custom Field Label plugin | 为自定义字段新增 `SQL` 与 `SQL search` 类型，支持 SQL 表达式查询、表单联动参数、多选、默认值与严格校验 | `2.9.1` | Hui Wang（原著：Alexey Smirnov） | 维护：[hwiwang/custom_field_sql](https://github.com/hwiwang/custom_field_sql)<br>上游：[apsmir/custom_field_sql](https://github.com/apsmir/custom_field_sql) |
| `redmine_importer`<br>Issue Importer | 面向 Redmine 5/6/7 适配增强的问题批量导入插件，支持 CSV、含附件 ZIP 压缩包、含内嵌/浮动图片的 Excel（`.xlsx`）导入，以及带实时进度条的分批导入 | `2.0` | hwiwang 维护（原著：Martin Liu / Leo Hourvitz / Stoyan Zhekov / Jérôme Bataille / Agileware Inc.） | 维护：[hwiwang/redmine_importer](https://github.com/hwiwang/redmine_importer)<br>上游：[agileware-jp/redmine_importer](https://github.com/agileware-jp/redmine_importer) |
| `redmine_serial_number_field`<br>Redmine Serial Number Field | 为问题自定义字段提供「自动流水号」格式，在新建/更新或批量操作问题时按指定正则规则自动分配连续编号，已适配 Redmine 5/6/7 | `4.1.0` | Matsukei Co.,Ltd（hwiwang 维护） | 维护：[hwiwang/redmine_serial_number_field](https://github.com/hwiwang/redmine_serial_number_field)<br>上游：[matsukei/redmine_serial_number_field](https://github.com/matsukei/redmine_serial_number_field) |
| `redmine_view_customize`<br>View Customize plugin | 按路径/页面条件向 Redmine 界面注入自定义 JavaScript、CSS 或 HTML 代码以定制页面交互与展示 | `3.7.1` | onozaty（hwiwang 维护） | 维护：[hwiwang/redmine_view_customize](https://github.com/hwiwang/redmine_view_customize)<br>上游：[onozaty/redmine-view-customize](https://github.com/onozaty/redmine-view-customize) |
| `redmineup_tags`<br>Redmine Tags plugin (Light version) | 为问题提供标签（Tags）管理、筛选、统计与侧边栏展示功能，基于 RedmineUP Tags 维护的 Redmine 7（Rails 8 / Zeitwerk）兼容分支 | `2.0.14.1` | RedmineUP（hwiwang 维护） | 维护：[hwiwang/redmineup_tags](https://github.com/hwiwang/redmineup_tags)<br>上游：[RedmineUP Tags](https://www.redmineup.com/pages/plugins/tags/) |

### 第三方原版插件（7 个）

| 目录 / 插件名称 | 功能简介 | 版本 | 作者 / 维护者 | 项目地址 |
| --- | --- | --- | --- | --- |
| `redmine_checklists`<br>Redmine Checklists plugin (Light version) | 为问题添加检查清单（Checklist）子项，支持勾选完成状态、编辑维护及操作日志记录 | `3.1.27` | RedmineUP | [RedmineUP Checklists](https://www.redmineup.com/pages/plugins/checklists) |
| `redmine_custom_workflows`<br>Redmine Custom Workflow plugin | 支持用 Ruby 脚本编写自定义工作流规则，在问题、附件、工时、用户、版本、Wiki 等对象变更时触发属性修改、自动建单或自定义校验 | `3.1.2` | Anton Argirov / Karel Pičman | [anteo/redmine_custom_workflows](https://github.com/anteo/redmine_custom_workflows)（[Redmine 插件页](https://www.redmine.org/plugins/redmine_custom_workflows)） |
| `redmine_dashboard`<br>Redmine Dashboard plugin | 为项目提供可拖拽的任务看板（Task Board）与规划看板，支持自定义列、分组折叠、筛选以及快捷编辑负责人与进度 | `2.16.0` | Jan Graichen | [jgraichen/redmine_dashboard](https://github.com/jgraichen/redmine_dashboard) |
| `redmine_indicator`<br>Redmine Indicator | 在「我的工作台」和项目概览页添加核心统计指标卡片（按优先级、状态、跟踪标签、截止时间统计问题） | `0.3.1` | Frederic Aoustin | [fraoustin/redmine_indicator](https://github.com/fraoustin/redmine_indicator) |
| `redmine_issue_trash`<br>Redmine Issue Trash | 为误删问题提供回收站与恢复能力（需在项目模块与角色权限中启用相应权限） | `1.0.3` | Agileware Inc. | [agileware-jp/redmine_issue_trash](https://github.com/agileware-jp/redmine_issue_trash) |
| `redmine_or_filters`<br>Redmine or filter | 为 Redmine 问题查询筛选条件增加逻辑「或（OR）」组合过滤能力 | `0.0.1` | Alexey Smirnov | [apsmir/redmine_or_filters](https://github.com/apsmir/redmine_or_filters) |
| `redmine_searchable_selectbox`<br>Redmine Searchable Selectbox | 使用 Select2 替换 Redmine 原生下拉框，使筛选器和表单中的下拉选择框支持关键词搜索 | `0.1.11` | Far End Technologies Corporation（原著：ishikawa999） | [farend/redmine_searchable_selectbox](https://github.com/farend/redmine_searchable_selectbox) |

### 插件部署与依赖说明

- **Gem 依赖与数据库迁移**：`redmine_checklists` / `redmineup_tags`（`redmineup`）、`redmine_custom_workflows`（`acts_as_list`）、`redmine_dashboard`（`slim-rails`）包含额外 Gem 依赖，另有 8 个插件含数据库迁移；按默认配置 `REDMINE_PLUGINS_MIGRATE=1` 启动容器时，官方 entrypoint 会自动执行 `bundle install` 与 `rake redmine:plugins:migrate`。
- **外部引擎依赖**：`redmine_engineering_report` 需配合独立的报告渲染引擎（[redmine-report-generator](https://github.com/hwiwang/redmine-report-generator)）使用，并在「管理 → 插件 → 配置」中填写引擎地址（默认 `http://127.0.0.1:3100`）与共享密钥。
- **目录名约定**：`redmine_view_customize` 已在维护分支中将注册 ID 适配为目录名 `redmine_view_customize`，无需按上游文档改名为 `view_customize`。
- **许可证说明**：`redmine_checklists`、`redmineup_tags` 及下方的 `a1` / `circle` 主题包含 RedmineUP 发行组件（Ruby 代码为 GPL，部分静态资源受 RedmineUP 专有使用协议约束），使用时请遵循各自目录内 `doc/LICENSE`。

## 内置主题清单（共 3 个）

在「管理 → 配置 → 显示 → 主题」中可直接切换以下主题：

| 目录 / 主题名称 | 风格与特性 | 版本 | 作者 / 维护者 | 项目地址 |
| --- | --- | --- | --- | --- |
| `TW-Style-2.2.0`<br>TW-Style | 简洁现代的中英文视觉友好主题，支持按问题优先级区分列表颜色与自定义 Logo（MIT 许可） | `2.2.0` | Tomy Shen（Redmine-TW） | [tomy-shen/TW-Style](https://github.com/tomy-shen/TW-Style)（[Redmine-TW](https://redmine-tw.net)） |
| `a1`<br>A1 Theme | 经典深色顶栏与高对比度商务风格主题，强调高可读性与响应式布局 | `3.0.0` | Kirill Bezrukov / RedmineUP | [RedmineUP A1 Theme](https://www.redmineup.com/pages/themes/a1-theme) |
| `circle`<br>Circle Theme | 扁平化轻圆角现代风格主题，界面清爽通透并支持响应式适配 | `2.1.5` | Kirill Bezrukov / RedmineUP | [RedmineUP Circle Theme](https://www.redmineup.com/pages/themes/circle-theme) |

## 现有实例说明

当前 `/opt/disk/redmine` 是已有实例：容器 `redmine`、端口 `3000`，数据库 `redminetest`。
仓库里的 `docker-compose.yml` 未设置 `.env` 时默认保持 `redmine` / `3000`，但仍建议已有实例也创建自己的 `.env` 明确配置，避免误操作。

## Git 管理说明

- 已跟踪：`docker-compose.yml`、`.env.example`、`config/configuration.yml.example`、`README.md`、`plugins/`、`themes/`
- 不跟踪：`.env`、`config/configuration.yml`、`files/`、`backups/`、运行日志等
