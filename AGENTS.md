# AGENTS.md

> AI Agent Guidelines for OpenClawInfra
> ALL changes must adhere to these rules.

## Scope
- Primary Codebase: This repository (openClawInfra)
- Tech Stack: TBD

## Directory Structure
- docs/               Project documentation
- docs/rfc/           Requests for Comments
- docs/decisions/     Architecture Decision Records
- scripts/            Automation scripts
- tests/fixtures/     Test fixtures for TDD

## Coding Standards
- Follow existing conventions and keep changes minimal
- Prefer small, focused commits and clear diffs
- Do not add new dependencies without justification
- Prefer IaC-first changes: encode infrastructure behavior in Terraform/startup scripts and avoid manual VM tweaks

## Container Image Policy
- Image contents: built from the OpenClaw repo in /opt/openclaw using the Dockerfile; includes app code and build artifacts
- Rebuild & push image when: you change app code, Dockerfile, or runtime build outputs under /opt/openclaw
- No rebuild needed when: you only change runtime config under /home/openclaw/.openclaw (backup these files instead)
- Persist/backup: use the existing R2 backup for /home/openclaw/.openclaw (credentials, OAuth, config)
- Tagging: keep latest only; re-push latest after rebuild so new VMs pull the updated image

## Do / Don't
| Do | Don't |
|----|-------|
| Write tests first (TDD) | Commit without tests where applicable |
| Keep files ASCII unless needed | Introduce secrets into repo |

## Testing Strategy
- TDD: Create fixture -> Write failing test -> Implement -> Refactor
- Fixtures go in tests/fixtures/
