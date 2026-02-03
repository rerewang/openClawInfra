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
