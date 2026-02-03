#!/bin/bash
set -e

# --- Configuration ---
# Load env vars if available (injected by startup-script.sh metadata)
if [ -f /opt/openclaw/.env ]; then
    export $(grep -v '^#' /opt/openclaw/.env | xargs)
fi

BACKUP_SOURCE="/home/openclaw/.openclaw"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="/tmp/openclaw_backup_${TIMESTAMP}.tar.gz"
REMOTE_NAME="r2"

# R2 configs now loaded from .env file above

# Helper to send Discord notifications
send_discord_msg() {
    local status=$1
    local message=$2
    local color=15548997 # Red
    [ "$status" == "SUCCESS" ] && color=5763719 # Green
    
    if [ ! -z "$DISCORD_WEBHOOK_URL" ]; then
        curl -H "Content-Type: application/json" \
             -d "{
                \"embeds\": [{
                    \"title\": \"OpenClaw Backup $status\",
                    \"description\": \"$message\",
                    \"color\": $color,
                    \"fields\": [
                        {\"name\": \"File\", \"value\": \"openclaw_backup_${TIMESTAMP}.tar.gz\", \"inline\": true},
                        {\"name\": \"Size\", \"value\": \"$(du -h $BACKUP_FILE | cut -f1)\", \"inline\": true}
                    ]
                }]
             }" \
             "$DISCORD_WEBHOOK_URL" || true
    fi
}

error_handler() {
    send_discord_msg "FAILURE" "🚨 OpenClaw backup failed! Check logs."
    rm -f "$BACKUP_FILE"
    exit 1
}
trap 'error_handler' ERR

# --- 1. Check Dependencies ---
if ! command -v rclone &> /dev/null; then
    echo "Installing rclone..."
    curl https://rclone.org/install.sh | sudo bash
fi

# --- 2. Check Configuration ---
if [ -z "$R2_ACCESS_KEY_ID" ] || [ -z "$R2_SECRET_ACCESS_KEY" ]; then
    echo "❌ R2 credentials not found in environment."
    exit 1
fi

# --- 3. Configure Rclone (On-the-fly) ---
# We configure rclone via environment variables instead of config file
export RCLONE_CONFIG_R2_TYPE=s3
export RCLONE_CONFIG_R2_PROVIDER=Cloudflare
export RCLONE_CONFIG_R2_ACCESS_KEY_ID=$R2_ACCESS_KEY_ID
export RCLONE_CONFIG_R2_SECRET_ACCESS_KEY=$R2_SECRET_ACCESS_KEY
export RCLONE_CONFIG_R2_ENDPOINT=$R2_ENDPOINT_URL
# Critical: Disable bucket verification to prevent 403 on scoped tokens
export RCLONE_S3_NO_CHECK_BUCKET=true
export RCLONE_S3_NO_HEAD=true

echo "ℹ️  R2 Config: Endpoint=${R2_ENDPOINT_URL}, Bucket=${R2_BUCKET_NAME}"

# --- 4. Create Backup ---
echo "📦 Creating backup archive..."
# OpenClaw doesn't need to be stopped (unlike n8n SQLite)
tar -czf "$BACKUP_FILE" -C "$BACKUP_SOURCE" .

# --- 5. Upload ---
echo "☁️ Uploading to Cloudflare R2 ($R2_BUCKET_NAME)..."
# Use copyto to specify exact destination filename, bypassing listing
rclone copyto "$BACKUP_FILE" "$REMOTE_NAME:$R2_BUCKET_NAME/$(basename $BACKUP_FILE)" --no-check-dest

# --- 6. Notify & Cleanup ---
echo "✅ Backup complete!"
send_discord_msg "SUCCESS" "OpenClaw backup uploaded to R2 successfully."

# Remove local file AFTER notification
rm "$BACKUP_FILE"

echo "🧹 Cleaning up OpenClaw backups older than 7 days..."
rclone delete "$REMOTE_NAME:$R2_BUCKET_NAME" --min-age 7d --include "openclaw_backup_*.tar.gz" 2>/dev/null || echo "⚠️ Retention cleanup skipped (no list permission, use R2 Lifecycle instead)"
