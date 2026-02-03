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
