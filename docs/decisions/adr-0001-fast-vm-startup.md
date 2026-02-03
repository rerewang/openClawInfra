# ADR-0001: Fast VM Startup Strategy for OpenClaw

- Status: Accepted
- Date: 2026-02-03

## Context
VM restarts were slow and unpredictable. Startup scripts performed heavy work:
- System upgrades and large package installs (apt-get upgrade, google-cloud-cli).
- Local Docker image builds (pnpm install + build) on every fresh VM.
- Artifact Registry (AR) image pulls were bypassed because openclaw_image was set to openclaw:local.

These steps caused 10-60 minute startup times and inconsistent outcomes.

## Decision
Adopt a fixed boot strategy that prioritizes fast restarts and predictable new-VM provisioning.

1. Keep startup scripts minimal and avoid heavy installs or upgrades.
2. Default to pulling the OpenClaw image from Artifact Registry for new VMs.
3. On restart, skip pulls if the image already exists locally.
4. Use docker-credential-gcr for faster registry authentication instead of gcloud.
5. Keep local build as a fallback only if AR pull fails.

## Consequences
### Positive
- VM restarts are fast when the image exists locally.
- New VMs pull a prebuilt image from AR instead of compiling locally.
- Fewer moving parts in startup reduce failure surface.

### Negative
- Initial AR pull still depends on network speed.
- Requires maintaining the AR image as the source of truth.
