# redmine_serial_number_field 二次开发与升级计划 (Redmine 5 / 6 / 7)

上游仓库：`https://github.com/matsukei/redmine_serial_number_field`（MIT License）

## 1. 拉取上游源码（不冲突方式）

由于本目录已初始化，可在当前目录下直接关联并拉取上游代码：

```bash
cd /opt/disk/projects/redmine_serial_number_field
git init
git remote add upstream https://github.com/matsukei/redmine_serial_number_field.git
git fetch upstream
git checkout -b main upstream/master
```

> 如需推送到自己的私有/公开仓库，再执行 `git remote add origin <你的仓库地址>`。

## 2. 核心改造清单

- [ ] **Zeitwerk 自动加载适配**
  - 检查 `init.rb`，移除/替换废弃的 `require_dependency`
  - 核对 `lib/` 下文件路径与模块/类命名空间严格一致
  - 确认 `Redmine::FieldFormat.add` 在 `Rails.application.config.after_initialize` 或 `to_prepare` 中注册
- [ ] **Ruby 3.x 关键字参数兼容**
  - 全局排查 `formatted_value`、`cast_single_value`、`validate_custom_value` 及视图 helper 覆写
  - 将传递哈希选项的调用显式解包为 `**options`
- [ ] **Redmine 6 / 7 视图与声明适配**
  - 检查 `app/views/custom_fields/formats/` 下的 `.erb` 模板与新版表单/SVG 图标规范对齐
  - 更新 `init.rb` 中的 `requires_redmine` 版本声明并清理废弃语法

## 3. Docker 验证命令

```bash
# 重启 Redmine 容器并查看启动日志
docker compose restart redmine && docker compose logs -f redmine

# 校验 Zeitwerk 自动加载规范
docker compose exec redmine bundle exec rake zeitwerk:check RAILS_ENV=production
```
