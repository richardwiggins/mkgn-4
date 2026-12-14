#!/usr/bin/env bash
# Copy live content down to the local MAMP site.
#
#   ./pull-db.sh               back up local DB, import the live DB, sync live
#                              uploads into craft/web/uploads, run craft up
#   ./pull-db.sh --no-uploads  ...but skip the uploads sync
#
# Uploads are synced by default because the live DB references images that
# may only exist on live, and Imager throws (500s) on missing files. The
# first sync is about 180 MB; later ones only copy what changed.
#
# Live runs MariaDB and MAMP runs MySQL 5.7, so the dump is adjusted before
# import (MariaDB's sandbox header removed, utf8mb3 renamed to utf8).

set -euo pipefail

SSH_HOST="mkgn"
MAMP_MYSQL_BIN="/Applications/MAMP/Library/bin/mysql57/bin"
# Craft 3.9 supports PHP 7.2.5 to 8.2, so use MAMP's 8.2
PHP_BIN="$(ls -d /Applications/MAMP/bin/php/php8.2.*/bin/php 2>/dev/null | tail -1)"

WITH_UPLOADS=1
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-uploads) WITH_UPLOADS=0 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

if [[ -z "$PHP_BIN" ]]; then
  echo "No PHP 8.2 found in /Applications/MAMP/bin/php/." >&2
  exit 1
fi

cd "$(dirname "$0")/craft"

# Use MAMP's mysqldump/mysql (Homebrew's can't authenticate against MySQL 5.7)
export PATH="$MAMP_MYSQL_BIN:$PATH"
craft() { "$PHP_BIN" -d error_reporting='E_ALL & ~E_DEPRECATED' -d display_errors=0 craft "$@"; }

echo "==> Backing up local database"
craft db/backup --interactive=0 | grep -i 'backup file' || true

echo "==> Dumping live database"
REMOTE_FILE="$(ssh -o BatchMode=yes "$SSH_HOST" 'php craft db/backup --zip=0 --interactive=0' \
  | sed -nE 's/.*Backup file: ([^ ]+\.sql).*/\1/p')"
if [[ -z "$REMOTE_FILE" ]]; then
  echo "Live backup failed." >&2
  exit 1
fi
LOCAL_FILE="storage/backups/live--$(basename "$REMOTE_FILE")"
mkdir -p storage/backups
scp -q -o BatchMode=yes "$SSH_HOST:$REMOTE_FILE" "$LOCAL_FILE"

echo "==> Converting MariaDB dump for MySQL 5.7"
FIXED_FILE="${LOCAL_FILE%.sql}.mysql57.sql"
sed -e '1{/enable the sandbox mode/d;}' -e 's/utf8mb3/utf8/g' "$LOCAL_FILE" > "$FIXED_FILE"

echo "==> Importing into local database"
craft db/restore "$FIXED_FILE" --interactive=0
rm -f "$LOCAL_FILE"

if [[ $WITH_UPLOADS -eq 1 ]]; then
  echo "==> Syncing uploads"
  rsync -az --partial -e "ssh -o BatchMode=yes" "$SSH_HOST:public_html/uploads/" web/uploads/
fi

echo "==> Applying local project config and migrations"
craft up --interactive=0

echo "==> Done. Local now has live content from $(basename "$REMOTE_FILE")"
