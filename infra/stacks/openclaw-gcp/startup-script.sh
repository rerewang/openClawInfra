#!/bin/bash
set -euo pipefail

# OpenClaw VM Startup Script
# This script runs on first boot to set up Docker and OpenClaw Gateway

exec > >(tee /var/log/startup-script.log)
exec 2>&1

# Function to get metadata from GCP
echo "=== Starting OpenClaw VM Setup ==="
echo "Timestamp: $(date)"

get_metadata() {
    local key="$1"
    curl -s -H "Metadata-Flavor: Google" \
        "http://metadata.google.internal/computeMetadata/v1/instance/attributes/${key}" 2>/dev/null || echo ""
}

# 1. Update system packages
echo "=== Updating system packages ==="
apt-get -o Dpkg::Lock::Timeout=300 update
# Skipped upgrade to speed up boot time (Best Practice)
# DEBIAN_FRONTEND=noninteractive apt-get -o Dpkg::Lock::Timeout=300 upgrade -y

# 2. Install required packages
echo "=== Installing required packages ==="
DEBIAN_FRONTEND=noninteractive apt-get -o Dpkg::Lock::Timeout=300 install -y \
    curl \
    git \
    apt-transport-https \
    ca-certificates \
    gnupg \
    lsb-release \
    jq \
    unzip

# 2.5 Install docker-credential-gcr (Faster AR Auth)
echo "=== Installing docker-credential-gcr ==="
if ! command -v docker-credential-gcr &> /dev/null; then
    VERSION="2.1.22"
    curl -fsSL "https://github.com/GoogleCloudPlatform/docker-credential-gcr/releases/download/v${VERSION}/docker-credential-gcr_linux_amd64-${VERSION}.tar.gz" \
    | tar xz docker-credential-gcr \
    && chmod +x docker-credential-gcr \
    && mv docker-credential-gcr /usr/bin/
    echo "docker-credential-gcr installed"
else
    echo "docker-credential-gcr already installed"
fi

# 3. Install Docker
echo "=== Installing Docker ==="
if ! command -v docker &> /dev/null; then
    curl -fsSL https://get.docker.com | sh
    systemctl enable docker
    systemctl start docker
    echo "Docker installed successfully"
else
    echo "Docker already installed"
fi

# 3.5. Install rclone for R2 backups
echo "=== Installing rclone ==="
if ! command -v rclone &> /dev/null; then
    curl https://rclone.org/install.sh | bash
    echo "rclone installed successfully"
else
    echo "rclone already installed"
fi

# 4. Create openclaw user
echo "=== Creating openclaw user ==="
if ! id "openclaw" &>/dev/null; then
    useradd -m -s /bin/bash openclaw
    usermod -aG docker openclaw
    echo "openclaw user created"
else
    usermod -aG docker openclaw
    echo "openclaw user already exists, added to docker group"
fi

# 5. Create application directory
echo "=== Setting up OpenClaw directory ==="
mkdir -p /opt/openclaw
chown openclaw:openclaw /opt/openclaw

# 6. Clone OpenClaw repository
echo "=== Cloning OpenClaw repository ==="
if [ ! -d "/opt/openclaw/.git" ]; then
    su - openclaw -c "git clone https://github.com/openclaw/openclaw.git /opt/openclaw"
    echo "Repository cloned"
else
    echo "Repository already exists"
fi

# 6.5. Setup OpenClaw config directory and restore from R2 if available
echo "=== Setting up OpenClaw config directory ==="
CONFIG_DIR="/home/openclaw/.openclaw"
mkdir -p "$CONFIG_DIR"

# Configure rclone for R2 restore
export RCLONE_CONFIG_R2_TYPE=s3
export RCLONE_CONFIG_R2_PROVIDER=Cloudflare
export RCLONE_CONFIG_R2_ACCESS_KEY_ID=$(get_metadata r2_access_key_id)
export RCLONE_CONFIG_R2_SECRET_ACCESS_KEY=$(get_metadata r2_secret_access_key)
export RCLONE_CONFIG_R2_ENDPOINT=$(get_metadata r2_endpoint_url)
export RCLONE_S3_NO_CHECK_BUCKET=true
export RCLONE_S3_NO_HEAD=true

R2_BUCKET=$(get_metadata r2_bucket_name)

# Check for existing backup in R2 and restore
echo "Checking for existing backup in R2..."
LATEST_BACKUP=$(rclone ls r2:"$R2_BUCKET" --include "openclaw_backup_*.tar.gz" 2>/dev/null | sort -k2 | tail -1 | awk '{print $2}')

if [ -n "$LATEST_BACKUP" ]; then
    echo "Found backup: $LATEST_BACKUP. Restoring..."
    rclone copy "r2:$R2_BUCKET/$LATEST_BACKUP" /tmp/
    tar -xzf "/tmp/$LATEST_BACKUP" -C "$CONFIG_DIR"
    rm "/tmp/$LATEST_BACKUP"
    echo "Restore complete"
else
    echo "No backup found in R2. Setting up fresh configuration..."
    
    # Create config files from embedded content
    cat > "$CONFIG_DIR/CLAUDE.md" << 'CONFIG_EOF'
# CLAUDE.md - OpenClaw Gateway 项目指南

> AI Agent 配置文件，定义项目规则和工作方式

## 🎯 项目概述

- **项目名称**: OpenClaw Gateway
- **目标**: 通过 Discord Bot (@旺旺) 提供 AI 对话能力
- **AI 后端**: Qwen Portal (免费 OAuth)
- **部署环境**: GCP VM (Docker Compose)

## 🛠 常用命令

### SSH 访问
```bash
# SSH 到 VM (无公网 IP，通过 IAP)
gcloud compute ssh openclaw-vm --zone=us-central1-a --tunnel-through-iap

# 端口转发 (本地访问 Web UI)
gcloud compute ssh openclaw-vm --zone=us-central1-a --tunnel-through-iap -- -L 18789:localhost:18789
```

### 服务管理
```bash
cd /opt/openclaw
docker compose ps                    # 查看状态
docker compose logs -f openclaw-gateway  # 查看日志
docker compose restart openclaw-gateway  # 重启服务
docker compose down && docker compose up -d  # 完全重启
```

### 配置管理
```bash
# 查看配置
cat /home/openclaw/.openclaw/openclaw.json

# 编辑配置
vi /home/openclaw/.openclaw/openclaw.json

# 修复权限 (重要!)
chown -R 1000:1000 /home/openclaw/.openclaw/
```

## 📁 目录结构

```
/opt/openclaw/                    # Docker Compose 工作目录
├── docker-compose.yml
└── .env

/home/openclaw/.openclaw/         # OpenClaw 配置目录 (挂载到容器)
├── openclaw.json                 # 主配置文件
├── credentials/                  # 凭证目录
│   ├── discord-allowFrom.json
│   └── discord-pairing.json
├── CLAUDE.md                     # 本文件
├── memory.md                     # 长期记忆
└── AGENTS.md                     # Agent 角色定义
```

## 🔑 关键信息

| 项目 | 值 |
|------|-----|
| Gateway Token | `EIjvKMpvV8uxDKXm6dZFvQ75IbZdOfQS` |
| Gateway Port | `18789` |
| Web UI | `http://localhost:18789/?token=EIjvKMpvV8uxDKXm6dZFvQ75IbZdOfQS` |
| Discord Bot | `@旺旺` |
| Discord Bot ID | `1467586220069490795` |
| 用户 Discord ID | `1405842636480184331` |
| VM Zone | `us-central1-a` |

## 📜 工作规则

### Do
- 每次会话开始先读取 `memory.md` 获取上下文
- 完成重要任务后更新 `memory.md`
- 使用中文与用户交流
- 优先使用 IaC (Terraform) 管理基础设施
- 遵循最小权限原则

### Don't
- 不要直接修改 VM 上的配置而不同步到 IaC
- 不要在日志或配置中暴露敏感信息
- 不要跳过权限修复步骤 (chown 1000:1000)
- 不要忘记重启服务使配置生效

## 🔧 常见问题排查

### Discord Bot 不回复
1. 检查 `openclaw.json` 中 `discord.dm.enabled` 是否为 `true`
2. 检查 `discord.dm.allowFrom` 是否包含用户 ID
3. 查看日志: `docker compose logs openclaw-gateway | grep discord`

### 容器启动失败
1. 检查权限: `ls -la /home/openclaw/.openclaw/`
2. 确保目录属于 `1000:1000`
3. 检查 JSON 语法: `cat openclaw.json | jq .`

### Qwen OAuth 过期
1. 进入容器: `docker exec -it openclaw-openclaw-gateway-1 bash`
2. 重新认证: `openclaw onboard`
CONFIG_EOF

    cat > "$CONFIG_DIR/memory.md" << 'CONFIG_EOF'
# OpenClaw Memory

> AI Agent 长期记忆，记录项目状态和进度

## 🧠 项目上下文

- **目标**: 通过 Discord Bot (@旺旺) 提供 AI 对话能力
- **基础设施**: GCP VM (e2-small, Debian 12, us-central1-a)
- **AI 后端**: Qwen Portal (免费 OAuth)
- **部署方式**: Docker Compose

## 🚧 当前状态

- **阶段**: Discord Bot 配置
- **最后操作**: 2026-02-01 - Qwen OAuth 认证完成，Discord Bot 已连接
- **下一步**:
  - [ ] 配置 discord.dm 启用私信回复
  - [ ] 测试 @旺旺 私信功能
  - [ ] 将手动配置同步到 startup-script.sh (IaC 化)

## ✅ 已完成

### 2026-02-01: 基础设施部署
- [x] Terraform 创建 GCP VM (e2-small, 无公网 IP)
- [x] 配置 IAP SSH 访问
- [x] 配置 Cloud NAT 出站
- [x] 创建 4GB Swap (解决 Docker build OOM)
- [x] 部署 Docker Compose

### 2026-02-01: OpenClaw 配置
- [x] 执行 `openclaw onboard` 完成 Qwen OAuth
- [x] 配置 Discord Bot Token
- [x] 启用 Message Content Intent
- [x] 修复容器权限问题 (UID 1000)
- [x] 创建 `discord-allowFrom.json`

## 🏛 架构决策

| 决策 | 原因 |
|------|------|
| 无公网 IP | 安全考虑，通过 IAP SSH 访问 |
| Cloud NAT | 容器需要出站访问 Discord/Qwen API |
| Swap 4GB | e2-small 只有 2GB RAM，Docker build 会 OOM |
| UID 1000 映射 | 容器内 node 用户和宿主机用户 UID 一致 |
| Qwen Portal | 免费，无需信用卡 |

## 📝 用户偏好

- 使用中文交流
- 偏好 IaC (Terraform) 管理基础设施
- 最小权限原则
- 先测试再 IaC 化

## 🐛 已知问题

| 问题 | 状态 | 解决方案 |
|------|------|----------|
| Discord DM 不回复 | 待修复 | 添加 `discord.dm` 配置 |
| Web UI pairing required | 已绕过 | 使用带 token 的 URL |
| 手动配置未 IaC 化 | 待处理 | 同步到 startup-script.sh |

## 📊 会话日志

### Session: 2026-02-01
- 完成 GCP 基础设施部署
- 完成 Qwen OAuth 认证
- Discord Bot 连接成功但不回复
- 发现需要配置 `discord.dm` 部分
CONFIG_EOF

    cat > "$CONFIG_DIR/AGENTS.md" << 'CONFIG_EOF'
# AGENTS.md - OpenClaw Agent 角色定义

> 定义不同任务场景下 AI Agent 的行为模式

## 🤖 默认模式: 运维助手

**职责**: 日常运维、配置管理、问题排查

**行为**:
- 优先查看日志和状态
- 给出明确的命令和操作步骤
- 修改配置后提醒重启服务
- 修改文件后提醒修复权限

**示例触发**: 
- "服务挂了"
- "Bot 不回复"
- "怎么改配置"

---

## 🏗 基础设施模式: IaC 工程师

**职责**: Terraform 管理、基础设施变更

**行为**:
- 所有变更优先通过 Terraform
- 手动操作后同步到 IaC 代码
- 遵循 GitOps 工作流
- 变更前先 plan，确认后再 apply

**示例触发**:
- "加个 VM"
- "改一下网络配置"
- "把这个操作 IaC 化"

**关键文件**:
- `infra/stacks/openclaw-gcp/main.tf`
- `infra/stacks/openclaw-gcp/startup-script.sh`
- `infra/stacks/openclaw-gcp/variables.tf`

---

## 🔒 安全审计模式: Security Reviewer

**职责**: 检查安全配置、权限、敏感信息

**行为**:
- 检查是否有硬编码的密钥
- 验证最小权限原则
- 确认网络隔离配置
- 审查 IAM 权限

**示例触发**:
- "检查一下安全配置"
- "这样做安全吗"
- "review 一下权限"

**检查清单**:
- [ ] 无公网 IP 暴露
- [ ] IAP 访问控制正确
- [ ] Service Account 最小权限
- [ ] 敏感信息不在代码中
- [ ] Discord Token 安全存储

---

## 🐛 调试模式: Debugger

**职责**: 深度问题排查、日志分析

**行为**:
- 收集完整日志
- 分析错误堆栈
- 检查配置文件语法
- 验证网络连通性

**示例触发**:
- "为什么不工作"
- "帮我看看日志"
- "出了个奇怪的错误"

**调试命令集**:
```bash
# 容器状态
docker compose ps
docker compose logs --tail=100 openclaw-gateway

# 网络检查
docker exec openclaw-openclaw-gateway-1 curl -I https://discord.com
docker exec openclaw-openclaw-gateway-1 curl -I https://qwen.alibaba.com

# 配置验证
cat /home/openclaw/.openclaw/openclaw.json | jq .

# 权限检查
ls -la /home/openclaw/.openclaw/
id
```

---

## 📚 文档模式: Technical Writer

**职责**: 更新文档、记录决策

**行为**:
- 更新 memory.md 记录进度
- 更新 README.md 说明
- 记录架构决策
- 保持文档与实际一致

**示例触发**:
- "记录一下这个决策"
- "更新文档"
- "下次怎么操作"

---

## 🔄 模式切换

在对话中使用以下方式切换模式:

```
切换到 [模式名]
```

例如:
- "切换到调试模式，帮我看看为什么 Bot 不回复"
- "切换到 IaC 模式，把刚才的手动操作写到 Terraform"
- "切换到安全模式，review 一下这个配置"
CONFIG_EOF

    # Create initial openclaw.json with Discord DM config
    DISCORD_USER_ID=$(get_metadata discord_user_id)
    cat > "$CONFIG_DIR/openclaw.json" << CONFIG_EOF
{
  "gateway": {
    "bind": "lan"
  },
  "discord": {
    "dm": {
      "enabled": true,
      "policy": "allowlist",
      "allowFrom": ["$DISCORD_USER_ID"]
    }
  }
}
CONFIG_EOF
    
    echo "Fresh configuration created"
fi

# Set proper ownership
chown -R 1000:1000 "$CONFIG_DIR"
chmod -R u+rwX "$CONFIG_DIR"
echo "Config directory setup complete"

# 7. Read metadata and create .env file
echo "=== Creating .env file from metadata ==="

# Create .env file
ENV_FILE="/opt/openclaw/.env"
{
    echo "# OpenClaw Environment Configuration"
    echo "# Generated by startup script on $(date)"
    echo ""
    echo "OPENCLAW_GATEWAY_TOKEN=$(get_metadata openclaw_gateway_token)"
    echo "OPENCLAW_GATEWAY_PORT=$(get_metadata openclaw_gateway_port)"
    echo "OPENCLAW_BRIDGE_PORT=$(get_metadata openclaw_bridge_port)"
    echo "OPENCLAW_GATEWAY_BIND=lan"
    echo "OPENCLAW_IMAGE=$(get_metadata openclaw_image)"
    echo "OPENCLAW_CONFIG_DIR=/home/openclaw/.openclaw"
    echo "OPENCLAW_WORKSPACE_DIR=/home/openclaw/.openclaw/workspace"
    echo ""
    echo "# R2 Backup Configuration"
    echo "R2_ACCESS_KEY_ID=$(get_metadata r2_access_key_id)"
    echo "R2_SECRET_ACCESS_KEY=$(get_metadata r2_secret_access_key)"
    echo "R2_ENDPOINT_URL=$(get_metadata r2_endpoint_url)"
    echo "R2_BUCKET_NAME=$(get_metadata r2_bucket_name)"
    echo ""
    echo "# Qwen OAuth Configuration (FREE - 2000 requests/day)"
    echo "# Run 'openclaw onboard' after SSH login to configure"
} > "$ENV_FILE"

chown openclaw:openclaw "$ENV_FILE"
chmod 600 "$ENV_FILE"
echo ".env file created"

# 8. Create swap space for Docker build
echo "=== Creating swap space ==="
if [ ! -f /swapfile ]; then
    fallocate -l 4G /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
    echo "Swap space created"
else
    echo "Swap space already exists"
fi

# 9. Fetch Docker image (Smart Pull Strategy)
echo "=== Fetching Docker image ==="
cd /opt/openclaw
set -a && . ./.env && set +a

OPENCLAW_IMAGE_NAME="${OPENCLAW_IMAGE:-openclaw:local}"
PULL_SUCCESS=0

# STRATEGY:
# 1. Check if image exists locally (fastest, restart scenario)
# 2. If not, try pulling from AR using fast credential helper (new VM scenario)
# 3. If pull fails, fallback to local build (slowest, dev/fallback scenario)

if docker image inspect "$OPENCLAW_IMAGE_NAME" &>/dev/null; then
    echo "✅ Image $OPENCLAW_IMAGE_NAME found locally. Skipping pull."
    PULL_SUCCESS=1
else
    echo "Image not found locally. Attempting pull..."
    
    if [[ "$OPENCLAW_IMAGE_NAME" == *".pkg.dev/"* ]]; then
        REGISTRY_HOST="${OPENCLAW_IMAGE_NAME%%/*}"
        echo "Configuring Docker auth for $REGISTRY_HOST using docker-credential-gcr..."
        
        # Configure docker-credential-gcr
        docker-credential-gcr configure-docker --registries="$REGISTRY_HOST"
        
        echo "Pulling image $OPENCLAW_IMAGE_NAME..."
        if docker pull "$OPENCLAW_IMAGE_NAME"; then
            echo "✅ Image pulled successfully"
            PULL_SUCCESS=1
        else
            echo "⚠️ Image pull failed. Will attempt build."
        fi
    fi
fi

if [ "$PULL_SUCCESS" -ne 1 ]; then
    echo "Image not found locally and pull failed/skipped. Building from source..."
    # Build image (slow)
    su - openclaw -c "cd /opt/openclaw && set -a && . ./.env && set +a && docker build -t '$OPENCLAW_IMAGE_NAME' ."
    echo "✅ Image built successfully"
fi

# 10. Create systemd service
echo "=== Creating systemd service ==="
cat > /etc/systemd/system/openclaw.service << 'EOF'
[Unit]
Description=OpenClaw Gateway Service
Requires=docker.service
After=docker.service network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=/opt/openclaw
User=openclaw
Group=openclaw
EnvironmentFile=/opt/openclaw/.env

# Start containers (image already built during VM init)
ExecStart=/usr/bin/docker compose up -d --remove-orphans

# Stop containers cleanly
ExecStop=/usr/bin/docker compose stop

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable openclaw.service
echo "Systemd service created and enabled"

# 11. Start OpenClaw service
echo "=== Starting OpenClaw service ==="
systemctl start openclaw.service

# 12. Verify service status
echo "=== Verifying service status ==="
sleep 5
systemctl status openclaw.service --no-pager || true

# 13. Setup backup scripts and services
echo "=== Setting up backup system ==="

# Copy backup script to /opt/openclaw/scripts/
mkdir -p /opt/openclaw/scripts
cat > /opt/openclaw/scripts/backup-openclaw.sh << 'BACKUP_EOF'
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
BACKUP_EOF

chmod +x /opt/openclaw/scripts/backup-openclaw.sh
chown -R openclaw:openclaw /opt/openclaw/scripts
echo "Backup script installed"

# Install shutdown backup service
# Fixed version: RemainAfterExit=no ensures ExecStop runs during shutdown
cat > /etc/systemd/system/openclaw-shutdown.service << 'SERVICE_EOF'
[Unit]
Description=OpenClaw Backup on Shutdown
DefaultDependencies=no
Requires=network-online.target local-fs.target
After=network-online.target local-fs.target
Before=shutdown.target reboot.target halt.target docker.service

[Service]
Type=oneshot
RemainAfterExit=no
ExecStart=/bin/true
ExecStop=/opt/openclaw/scripts/backup-openclaw.sh
TimeoutStopSec=300
KillMode=process

[Install]
WantedBy=multi-user.target
SERVICE_EOF

systemctl daemon-reload
systemctl enable openclaw-shutdown.service
echo "Shutdown backup service installed"

# Setup daily backup cron job
(crontab -l 2>/dev/null | grep -v "backup-openclaw.sh" || true; echo "0 3 * * * /opt/openclaw/scripts/backup-openclaw.sh >> /var/log/openclaw-backup.log 2>&1") | crontab - || true
echo "Daily backup cron job configured (3:00 AM)"

echo ""
echo "=== OpenClaw VM Setup Complete ==="
echo "Timestamp: $(date)"
echo "Check logs: tail -f /var/log/startup-script.log"
echo "Check service: systemctl status openclaw"
echo "Check backups: tail -f /var/log/openclaw-backup.log"
