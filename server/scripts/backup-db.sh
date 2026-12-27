#!/usr/bin/env bash
set -euo pipefail

# Daily PostgreSQL backup script for MAKSAAB production.
# Usage via cron: 0 3 * * * /path/to/server/scripts/backup-db.sh

BACKUP_DIR="${BACKUP_DIR:-/var/backups/maksaab}"
RETENTION_DAYS="${RETENTION_DAYS:-14}"
CONTAINER_NAME="${DB_CONTAINER:-}"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
OUT_FILE="${BACKUP_DIR}/maksaab-${TIMESTAMP}.sql.gz"

mkdir -p "$BACKUP_DIR"

if [[ -n "$CONTAINER_NAME" ]]; then
  docker exec "$CONTAINER_NAME" pg_dump -U "${POSTGRES_USER:-rewards}" "${POSTGRES_DB:-rewards}" | gzip > "$OUT_FILE"
else
  : "${DATABASE_URL:?Set DATABASE_URL or DB_CONTAINER}"
  pg_dump "$DATABASE_URL" | gzip > "$OUT_FILE"
fi

find "$BACKUP_DIR" -name 'maksaab-*.sql.gz' -type f -mtime +"$RETENTION_DAYS" -delete
echo "Backup saved: $OUT_FILE"
