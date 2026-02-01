# OpenClaw GCP Deployment

使用 Terraform 在 GCP 上一键部署 OpenClaw Gateway。

## 概述

此 Terraform 配置在 GCP Compute Engine 上部署 OpenClaw Gateway：

- **VM 规格**: e2-small, Debian 12, 20GB 磁盘
- **网络**: 无公网 IP，仅通过 IAP SSH 访问
- **安全**: 专用 Service Account，最小权限原则
- **自动化**: 启动脚本自动安装 Docker 并部署 OpenClaw

## 前置条件

- GCP 账号和 Project
- Terraform >= 1.0
- gcloud CLI 已安装并配置
- 启用以下 GCP API：
  - Compute Engine API
  - IAM API

## 快速开始

### 1. 配置变量

```bash
cd infra/stacks/openclaw-gcp
cp terraform.tfvars.example terraform.tfvars
```

编辑 `terraform.tfvars`，填入你的值：

```hcl
project_id = "your-gcp-project-id"
openclaw_gateway_token = "your-gateway-token"
```

### 2. 初始化 Terraform

```bash
terraform init
```

### 3. 查看执行计划

```bash
terraform plan
```

### 4. 部署

```bash
terraform apply
```

部署完成后，输出会显示 SSH 命令和后续步骤。

### 5. SSH 访问

使用 IAP SSH 连接（无需公网 IP）：

```bash
gcloud compute ssh openclaw-vm --zone=us-central1-a --tunnel-through-iap
```

### 6. 检查部署状态

```bash
# 查看启动日志
sudo tail -f /var/log/startup-script.log

# 检查服务状态
sudo systemctl status openclaw

# 查看 Docker 容器
docker ps
```

### 7. 访问 Gateway UI

通过 SSH 端口转发访问：

```bash
gcloud compute ssh openclaw-vm --zone=us-central1-a --tunnel-through-iap -- -L 18789:localhost:18789
```

然后在浏览器打开：http://localhost:18789

## 变量说明

| 变量名 | 描述 | 默认值 | 必需 |
|--------|------|--------|------|
| `project_id` | GCP Project ID | - | 是 |
| `region` | GCP 区域 | us-central1 | 否 |
| `zone` | GCP 可用区 | us-central1-a | 否 |
| `machine_type` | VM 规格 | e2-small | 否 |
| `disk_size_gb` | 磁盘大小 (GB) | 20 | 否 |
| `openclaw_gateway_token` | OpenClaw Gateway Token | - | 是 |
| `claude_session_key` | Claude AI Session Key | "" | 否 |

## 销毁资源

```bash
terraform destroy
```

## 故障排查

### 启动脚本失败

```bash
# 查看完整日志
sudo cat /var/log/startup-script.log

# 检查 cloud-init 状态
sudo cloud-init status
```

### Docker 服务未启动

```bash
# 检查 Docker 状态
sudo systemctl status docker

# 手动启动 OpenClaw
cd /opt/openclaw
sudo docker compose up -d
```

### IAP SSH 连接失败

1. 确认 gcloud CLI 已配置正确项目：
   ```bash
   gcloud config get-value project
   ```

2. 确认你有 IAP 访问权限：
   ```bash
   gcloud projects get-iam-policy YOUR_PROJECT_ID
   ```
   需要 `roles/iap.tunnelResourceAccessor` 角色

3. 检查防火墙规则：
   ```bash
   gcloud compute firewall-rules list --filter="name:allow-iap-ssh"
   ```

## 成本估算

- **e2-small VM**: ~$12/月 (us-central1)
- **20GB 磁盘**: ~$1/月
- **网络**: 免费 (无公网 IP)
- **IAP**: 免费

总计: ~$13/月 (持续运行)

## 安全特性

- ✅ 无公网 IP 暴露
- ✅ IAP SSH 安全隧道
- ✅ 专用 Service Account
- ✅ 敏感变量标记 `sensitive = true`
- ✅ 最小权限 IAM 角色

## 后续增强方向

- [ ] 独立 persistent disk 用于数据持久化
- [ ] Cloud Armor 防护
- [ ] Uptime checks 监控
- [ ] Budget alerts 成本告警
- [ ] HTTPS/TLS 证书
- [ ] 域名配置

## 参考

- [OpenClaw 官方仓库](https://github.com/openclaw/openclaw)
- [OpenClaw 文档](https://docs.openclaw.ai)
- [GCP IAP SSH 文档](https://cloud.google.com/iap/docs/using-tcp-forwarding)
- [Terraform GCP Provider](https://registry.terraform.io/providers/hashicorp/google/latest)
