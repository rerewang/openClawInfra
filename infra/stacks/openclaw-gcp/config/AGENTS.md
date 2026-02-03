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
