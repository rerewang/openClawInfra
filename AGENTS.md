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

## Do / Don't
| Do | Don't |
|----|-------|
| Write tests first (TDD) | Commit without tests where applicable |
| Keep files ASCII unless needed | Introduce secrets into repo |

## Testing Strategy
- TDD: Create fixture -> Write failing test -> Implement -> Refactor
- Fixtures go in tests/fixtures/
