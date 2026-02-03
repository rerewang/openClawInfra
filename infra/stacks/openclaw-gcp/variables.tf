variable "project_id" {
  description = "GCP Project ID"
  type        = string
}

variable "region" {
  description = "GCP Region"
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = "GCP Zone"
  type        = string
  default     = "us-central1-a"
}

variable "machine_type" {
  description = "VM Machine Type"
  type        = string
  default     = "e2-small"
}

variable "disk_size_gb" {
  description = "Boot Disk Size in GB"
  type        = number
  default     = 20
}

variable "openclaw_gateway_token" {
  description = "OpenClaw Gateway Token"
  type        = string
  sensitive   = true
}

variable "openclaw_image" {
  description = "OpenClaw Docker Image (defaults to Artifact Registry)"
  type        = string
  default     = null
}

variable "openclaw_gateway_port" {
  description = "OpenClaw Gateway Port"
  type        = number
  default     = 18789
}

variable "openclaw_bridge_port" {
  description = "OpenClaw Bridge Port"
  type        = number
  default     = 18790
}

variable "vm_name" {
  description = "VM Instance Name"
  type        = string
  default     = "openclaw-vm"
}

variable "r2_access_key_id" {
  description = "Cloudflare R2 Access Key ID"
  type        = string
  sensitive   = true
}

variable "r2_secret_access_key" {
  description = "Cloudflare R2 Secret Access Key"
  type        = string
  sensitive   = true
}

variable "r2_endpoint_url" {
  description = "Cloudflare R2 Endpoint URL"
  type        = string
}

variable "r2_bucket_name" {
  description = "Cloudflare R2 Bucket Name"
  type        = string
}

variable "discord_user_id" {
  description = "Discord User ID for DM allowlist"
  type        = string
}
