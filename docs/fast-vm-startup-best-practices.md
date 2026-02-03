# Fast VM Startup Best Practices (Reusable)

This guide captures a repeatable approach for fast VM boot and reliable service start.

## Goals
- Restarts finish in under 1 minute when the image is cached locally.
- New VMs pull a prebuilt image instead of building from source.
- Startup scripts are predictable, short, and failure-resistant.

## Standard Strategy
1. Use a prebuilt container image as the source of truth.
2. Configure Artifact Registry for image storage.
3. Keep startup scripts minimal: no system upgrades, no large installs.
4. Prefer fast auth helpers over full SDKs.
5. Treat local image build as a fallback only.

## Checklist
### Image Strategy
- Use Artifact Registry in the same region as the VM.
- Tag images explicitly and keep latest only if needed.
- Avoid local builds in startup scripts.

### Startup Script Design
- Do not run apt-get upgrade on boot.
- Limit installs to essential tools only.
- Use the following image fetch order:
  1. If image exists locally: skip pull.
  2. Else try pulling from AR with a fast auth helper.
  3. Else fallback to local build.

### Auth and Registry
- Prefer docker-credential-gcr over gcloud auth for speed.
- Grant the VM service account Artifact Registry reader role.

### Backup and Recovery
- Restore configuration from remote storage before starting services.
- Ensure backup scripts read credentials from a single source of truth.

## Example Pull Flow (Pseudo)
1. docker image inspect $IMAGE -> if exists, skip
2. docker-credential-gcr configure-docker -> docker pull $IMAGE
3. if pull fails -> docker build

## Common Pitfalls
- Hardcoding image to local (prevents AR pull).
- Running apt-get upgrade on every boot.
- Installing large SDKs in startup scripts.

## When to Change This Strategy
- You need sub-20s boot times: consider COS or golden images.
- You have frequent image rebuilds: add CI pipeline and push to AR.
