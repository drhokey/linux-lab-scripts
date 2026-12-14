#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$HOME/projects/jenkins-docker"
SRC_DIR="$PROJECT_DIR/data/jenkins_home"
BACKUP_DIR="$PROJECT_DIR/backups"
TIMESTAMP="$(date +%F_%H-%M-%S)"
ARCHIVE_PATH="$BACKUP_DIR/jenkins-home-${TIMESTAMP}.tar.gz"

mkdir -p "$BACKUP_DIR"

if [ ! -d "$SRC_DIR" ]; then
    echo "Каталог даних не знайдено: $SRC_DIR" >&2
    exit 1
fi

tar -czf "$ARCHIVE_PATH" \
    --exclude='jenkins_home/war' \
    --exclude='jenkins_home/logs/*.log' \
    --exclude='jenkins_home/workspace/*/target' \
    -C "$(dirname "$SRC_DIR")" "$(basename "$SRC_DIR")"

find "$BACKUP_DIR" -name "jenkins-home-*.tar.gz" -type f -mtime +14 -delete
echo "Резервну копію створено: $ARCHIVE_PATH"
