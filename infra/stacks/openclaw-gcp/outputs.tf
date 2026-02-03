# OpenClaw GCP Infrastructure Outputs

output "vm_name" {
  description = "Name of the OpenClaw VM instance"
  value       = google_compute_instance.openclaw.name
}

output "vm_zone" {
  description = "Zone where the OpenClaw VM is deployed"
  value       = google_compute_instance.openclaw.zone
}

output "vm_internal_ip" {
  description = "Internal IP address of the OpenClaw VM"
  value       = google_compute_instance.openclaw.network_interface[0].network_ip
}

output "service_account_email" {
  description = "Email of the service account used by the VM"
  value       = google_service_account.openclaw.email
}

output "ssh_command_iap" {
  description = "Command to SSH into the VM via IAP"
  value       = "gcloud compute ssh ${google_compute_instance.openclaw.name} --zone=${google_compute_instance.openclaw.zone} --tunnel-through-iap"
}

output "port_forward_command" {
  description = "Command to forward OpenClaw Gateway port to local machine"
  value       = "gcloud compute ssh ${google_compute_instance.openclaw.name} --zone=${google_compute_instance.openclaw.zone} --tunnel-through-iap -- -L 18789:localhost:18789"
}

output "startup_script_log" {
  description = "Path to startup script log on the VM"
  value       = "/var/log/startup-script.log"
}

output "artifact_registry_repository" {
  description = "Artifact Registry repository for OpenClaw images"
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/openclaw"
}

output "artifact_registry_image" {
  description = "Artifact Registry image reference for OpenClaw"
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/openclaw/gateway:latest"
}

output "docker_push_command" {
  description = "Command to tag and push the OpenClaw image to Artifact Registry"
  value       = "gcloud auth configure-docker ${var.region}-docker.pkg.dev --quiet && docker tag openclaw:local ${var.region}-docker.pkg.dev/${var.project_id}/openclaw/gateway:latest && docker push ${var.region}-docker.pkg.dev/${var.project_id}/openclaw/gateway:latest"
}

output "next_steps" {
  description = "Next steps after deployment"
  value       = <<-EOT
    1. SSH into the VM: gcloud compute ssh ${google_compute_instance.openclaw.name} --zone=${google_compute_instance.openclaw.zone} --tunnel-through-iap
    2. Check startup logs: sudo tail -f /var/log/startup-script.log
    3. Check service status: sudo systemctl status openclaw
    4. Forward Gateway port: gcloud compute ssh ${google_compute_instance.openclaw.name} --zone=${google_compute_instance.openclaw.zone} --tunnel-through-iap -- -L 18789:localhost:18789
    5. Access Gateway UI: http://localhost:18789 (after port forwarding)
  EOT
}
