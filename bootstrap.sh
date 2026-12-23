#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

if [ ! -f .env ]; then
  cp .env.example .env
  chmod 600 .env
  echo "[INFO] 已生成 .env，请先修改其中的 REDMINE_CONTAINER_NAME / REDMINE_HTTP_PORT / REDMINE_DB_* 等配置"
  echo "[INFO] 修改完成后执行: docker compose up -d"
fi

DATA_DIR="${REDMINE_DATA_DIR:-}"
if [ -z "$DATA_DIR" ] && [ -f .env ]; then
  val="$(grep -E '^[[:space:]]*REDMINE_DATA_DIR=' .env | tail -n 1 | cut -d= -f2- | tr -d '"' | tr -d "'" | sed -e 's/[[:space:]]*$//' || true)"
  DATA_DIR="${val:-.}"
fi
DATA_DIR="${DATA_DIR:-.}"

case "$DATA_DIR" in
  /*) DEST="$DATA_DIR" ;;
  *)  DEST="$ROOT/$DATA_DIR" ;;
esac

mkdir -p "$DEST/files" "$DEST/plugins" "$DEST/themes" "$DEST/config"
chmod 755 "$DEST" "$DEST/files" "$DEST/plugins" "$DEST/themes" "$DEST/config"

if [ ! -f "$DEST/config/configuration.yml" ]; then
  if [ -f "$ROOT/config/configuration.yml.example" ]; then
    cp "$ROOT/config/configuration.yml.example" "$DEST/config/configuration.yml"
  elif [ -f "$DEST/config/configuration.yml.example" ]; then
    cp "$DEST/config/configuration.yml.example" "$DEST/config/configuration.yml"
  else
    : > "$DEST/config/configuration.yml"
  fi
  echo "[INFO] 已创建 $DEST/config/configuration.yml，请按实际 SMTP 等配置修改"
fi

touch "$DEST/files/.gitkeep" "$DEST/plugins/.gitkeep" "$DEST/themes/.gitkeep"
echo "[OK] 实例目录已准备完成: $DEST"
echo "     files / plugins / themes / config/configuration.yml 均已存在"
if [ -f .env ] && grep -q 'REDMINE_DB_PASSWORD=change-me' .env; then
  echo "[WARN] .env 中 REDMINE_DB_PASSWORD 仍为示例值 change-me，请在启动前修改"
fi
