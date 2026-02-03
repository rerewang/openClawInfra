# OpenClaw GCP Infrastructure
# Main Terraform configuration for deploying OpenClaw Gateway on GCP

# Local values for resource naming and configuration
locals {
  common_labels = {
    app     = "openclaw"
    managed = "terraform"
  }
  openclaw_image_default = "${var.region}-docker.pkg.dev/${var.project_id}/openclaw/gateway:latest"
}

# Service Account for OpenClaw VM
resource "google_service_account" "openclaw" {
  account_id   = "openclaw-vm"
  display_name = "OpenClaw VM Service Account"
  description  = "Service account for OpenClaw Gateway VM"
}

# IAM binding for Secret Manager access (if needed in future)
resource "google_project_iam_member" "openclaw_secret_accessor" {
  project = var.project_id
  role    = "roles/secretmanager.secretAccessor"
  member  = "serviceAccount:${google_service_account.openclaw.email}"
}

# Artifact Registry repository for OpenClaw images
resource "google_artifact_registry_repository" "openclaw" {
  project       = var.project_id
  location      = var.region
  repository_id = "openclaw"
  format        = "DOCKER"
  description   = "OpenClaw Docker images"
  labels        = local.common_labels

  lifecycle {
    prevent_destroy = true
  }
}

# IAM binding for VM to pull images from Artifact Registry
resource "google_artifact_registry_repository_iam_member" "openclaw_reader" {
  project    = var.project_id
  location   = google_artifact_registry_repository.openclaw.location
  repository = google_artifact_registry_repository.openclaw.repository_id
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${google_service_account.openclaw.email}"
}

# IAM binding for VM to push images to Artifact Registry (one-time bootstrap)
resource "google_artifact_registry_repository_iam_member" "openclaw_writer" {
  project    = var.project_id
  location   = google_artifact_registry_repository.openclaw.location
  repository = google_artifact_registry_repository.openclaw.repository_id
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${google_service_account.openclaw.email}"
}

# Compute Engine Instance
resource "google_compute_instance" "openclaw" {
  name         = var.vm_name
  machine_type = var.machine_type
  zone         = var.zone

  labels = local.common_labels

  tags = ["iap-ssh", "openclaw"]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = var.disk_size_gb
      type  = "pd-standard"
    }
  }

  network_interface {
    network = "default"
    # No access_config = no public IP
  }

  metadata = {
    openclaw_gateway_token = var.openclaw_gateway_token
    openclaw_gateway_port  = var.openclaw_gateway_port
    openclaw_bridge_port   = var.openclaw_bridge_port
    openclaw_image         = coalesce(var.openclaw_image, local.openclaw_image_default)
    r2_access_key_id       = var.r2_access_key_id
    r2_secret_access_key   = var.r2_secret_access_key
    r2_endpoint_url        = var.r2_endpoint_url
    r2_bucket_name         = var.r2_bucket_name
    discord_user_id        = var.discord_user_id
  }

  metadata_startup_script = file("${path.module}/startup-script.sh")

  service_account {
    email  = google_service_account.openclaw.email
    scopes = ["cloud-platform"]
  }

  # Ensure the service account is created before the VM
  depends_on = [google_service_account.openclaw]

  lifecycle {
    prevent_destroy = false
  }
}

# Firewall rule for IAP SSH access
resource "google_compute_firewall" "allow_iap_ssh" {
  name    = "allow-iap-ssh"
  network = "default"

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  # IAP IP ranges
  source_ranges = [
    "35.235.240.0/20", # IAP TCP forwarding
    "130.211.0.0/22",  # Health checks (if needed)
    "35.191.0.0/16"    # Health checks (if needed)
  ]

  target_tags = ["iap-ssh"]
}

# Optional: Allow internal communication if needed
resource "google_compute_firewall" "allow_internal" {
  name    = "allow-internal-openclaw"
  network = "default"

  allow {
    protocol = "tcp"
    ports    = [var.openclaw_gateway_port, var.openclaw_bridge_port]
  }

  source_ranges = ["10.0.0.0/8"] # Internal VPC range only
  target_tags   = ["openclaw"]
}

# Cloud Router + NAT for private VM outbound internet access
resource "google_compute_router" "openclaw_nat_router" {
  name    = "openclaw-nat-router"
  network = "default"
  region  = var.region

  bgp {
    asn = 64514
  }
}

resource "google_compute_router_nat" "openclaw_nat" {
  name   = "openclaw-nat"
  router = google_compute_router.openclaw_nat_router.name
  region = var.region

  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}
