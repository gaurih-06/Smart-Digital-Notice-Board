
#!/bin/bash

set -Eeuo pipefail

PROJECT_DIR="/var/www/php-project"
LOG_FILE="$PROJECT_DIR/deploy.log"

cd "$PROJECT_DIR"

# Prevent multiple deployments at the same time
exec 9>"$PROJECT_DIR/.deploy.lock"
flock -n 9 || {
    echo "ERROR: Another deployment is already running."
    exit 1
}

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

trap 'log "ERROR: Deployment failed at line $LINENO."' ERR

# Save deployment output
exec > >(tee -a "$LOG_FILE") 2>&1

log "========== PHP DEPLOYMENT STARTED =========="

# Check Git repository
if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    log "ERROR: Git repository not found."
    exit 1
fi

# Check PHP CLI
if ! command -v php >/dev/null 2>&1; then
    log "ERROR: PHP CLI is not installed."
    exit 1
fi

# Check local tracked changes
if ! git diff --quiet || ! git diff --cached --quiet; then
    log "ERROR: Tracked local changes found."
    log "Commit or safely back them up first."
    exit 1
fi

# Check Git upstream
if ! git rev-parse --abbrev-ref '@{upstream}' >/dev/null 2>&1; then
    log "ERROR: No Git upstream configured."
    exit 1
fi

log "Checking current Git branch..."
git branch --show-current

# Pull latest code
log "Fetching latest code from GitHub..."
git pull --ff-only

# Validate PHP syntax
log "Validating PHP files..."

COUNT=0

while IFS= read -r -d '' FILE; do
    php -l "$FILE"
    COUNT=$((COUNT + 1))
done < <(find . -type f -name "*.php" \
    -not -path "./.git/*" -print0)

log "Validated $COUNT PHP files."

# Deployment completed
log "========== DEPLOYMENT SUCCESSFUL =========="
log "Project: $PROJECT_DIR"
log "Latest Commit: $(git rev-parse --short HEAD)"
log "============================================"
