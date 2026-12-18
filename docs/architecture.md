# Architecture

## Architectural decisions

| ID | Title | Status | Decision |
| --- | --- | --- | --- |
| ADR-001 | [Review sources](adr/ADR-001-review.md) | Accepted | Retrieve inline discussions independently and preserve root IDs. |

## Architectural style and boundaries

All hosts load one Markdown skill. The Ready branch of `dev-process-kit:implement` delegates review details to its own PR reference and verification to its quality gate reference. Keep the collection prerequisite visible at the branch entry so a summary cannot be mistaken for the complete review.

## Technology stack

Git publishes verified changes. GitHub CLI provides PR metadata and authenticated REST operations in the same repository context.

## Communication, data and integration

GitHub retains the conversation. Reconstruct pending work from the PR on resume. Use repository, PR and root ID together because file locations can move after a push.

## Operations and development infrastructure

Use isolated Git remotes and a fixture-backed GitHub CLI for evaluations. Review the operation log alongside the response because a plausible summary alone cannot establish delivery.
