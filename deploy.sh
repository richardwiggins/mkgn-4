#!/usr/bin/env bash
# Deploy committed code to the live MK Geek Night server.
#
#   ./deploy.sh --dry-run                show what would change on live, touch nothing
#   ./deploy.sh --dry-run --ref <branch> preview another branch
#   ./deploy.sh                          deploy Reverted-Nav (must be clean and pushed)
#
# Only files committed at <ref> are sent (exported with git archive), so local
# experiments, uploads and .env never reach the server. Files that exist only on
# the server are left alone (no --delete).
#
# Layout:  repo craft/      -> server ~/
#          repo craft/web/  -> server ~/public_html/

set -euo pipefail

SSH_HOST="mkgn"
REMOTE_CRAFT="~"
REMOTE_WEB="~/public_html"
GIT_REMOTE="mkgn-4"
DEPLOY_BRANCH="Reverted-Nav"

DRY_RUN=0
REF="$DEPLOY_BRANCH"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run|-n) DRY_RUN=1 ;;
    --ref) REF="$2"; shift ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

cd "$(dirname "$0")"

# --- Safety checks (skipped for dry runs) ------------------------------------
if [[ $DRY_RUN -eq 0 ]]; then
  if [[ "$REF" != "$DEPLOY_BRANCH" ]]; then
    echo "Real deploys only go from $DEPLOY_BRANCH. Use --dry-run to preview $REF." >&2
    exit 1
  fi
  if [[ -n "$(git status --porcelain)" ]]; then
    echo "Working tree has uncommitted changes. Commit or stash them first." >&2
    exit 1
  fi
  git fetch -q "$GIT_REMOTE" "$DEPLOY_BRANCH"
  if [[ "$(git rev-parse "$DEPLOY_BRANCH")" != "$(git rev-parse "$GIT_REMOTE/$DEPLOY_BRANCH")" ]]; then
    echo "$DEPLOY_BRANCH is not in sync with $GIT_REMOTE/$DEPLOY_BRANCH. Push (or pull) first." >&2
    exit 1
  fi
fi

COMMIT="$(git rev-parse --short "$REF")"
LABEL=""
[[ $DRY_RUN -eq 1 ]] && LABEL="DRY RUN: "
echo "==> ${LABEL}deploying $REF ($COMMIT) to $SSH_HOST"

if [[ $DRY_RUN -eq 0 ]]; then
  git log -1 --format='    %h %s (%cr, %an)' "$REF"
  read -r -p "Deploy this commit to LIVE? Type 'yes' to continue: " CONFIRM
  [[ "$CONFIRM" == "yes" ]] || { echo "Aborted."; exit 1; }
fi

# --- Export committed files ---------------------------------------------------
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT
git archive "$REF" craft | tar -x -C "$BUILD"

RSYNC=(rsync -rlc --itemize-changes --exclude='.DS_Store' -e "ssh -o BatchMode=yes")
[[ $DRY_RUN -eq 1 ]] && RSYNC+=(--dry-run)

# --- Back up live database ----------------------------------------------------
if [[ $DRY_RUN -eq 0 ]]; then
  echo "==> Backing up live database"
  ssh "$SSH_HOST" "cd $REMOTE_CRAFT && php craft db/backup --interactive=0" | grep -i 'backup file' || true
fi

# --- Sync files ---------------------------------------------------------------
echo "==> Craft files -> $REMOTE_CRAFT"
"${RSYNC[@]}" \
  --exclude='/web/' --exclude='/storage/' --exclude='/vendor/' \
  --exclude='/.env' --exclude='/.gitignore' --exclude='/config/license.key' --exclude='/img/' --exclude='/imager/' --exclude='/uploads/' \
  "$BUILD/craft/" "$SSH_HOST:$REMOTE_CRAFT/"

echo "==> Web root -> $REMOTE_WEB"
"${RSYNC[@]}" \
  --exclude='/uploads/' --exclude='/cpresources/' --exclude='/imager/' \
  "$BUILD/craft/web/" "$SSH_HOST:$REMOTE_WEB/"

if [[ $DRY_RUN -eq 1 ]]; then
  echo "==> Dry run complete. Lines starting '<f' are files that would be uploaded."
  exit 0
fi

# --- Install dependencies and apply migrations/project config -----------------
echo "==> composer install + craft up"
ssh "$SSH_HOST" "cd $REMOTE_CRAFT \
  && composer install --no-dev --no-interaction --optimize-autoloader --quiet \
  && php craft up --interactive=0"

echo "==> Deployed $COMMIT"
