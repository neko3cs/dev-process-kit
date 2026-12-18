# Specification

## Components and modules

Within `dev-process-kit:implement`, PR discovery identifies the open implementation PR for the Issue. Review handling owns feedback collection and replies. The implementation workflow owns corrections and quality gates.

## System state transitions

The PR stays Ready during routine corrections. If a human decision is required, publish verified independent fixes together, return the PR to Draft and record the question in the PR body and affected thread. Only resume toward Ready after the decision and verification.

## Processing rules

```mermaid
flowchart TD
    A[Read reviews and general comments] --> B[Read all inline comments]
    B --> C{Both reads complete?}
    C -->|No| D[E-01]
    C -->|Yes| E[Match requests to thread roots]
    E --> F[Verify and publish changes together]
    F --> G[Update PR and reply to each affected thread]
    G --> H{All replies confirmed?}
    H -->|No| I[E-02]
    H -->|Yes| J[Report outcomes]
```

1. Compare the Issue, PR body and diff with the frozen specification. Collect all pages of feedback for that PR before editing.
2. Identify outstanding requests and retain every affected root. Include new feedback received during correction. Stop for a separate design PR if the frozen specification needs correction.
3. Test before fixing, run the project’s quality gates and push changes once. If gates are unspecified, run all available local checks. Update the PR verification record before replying.

| Input | Expected result |
| --- | --- |
| Empty review body, inline request | Address the request and reply at its root. |
| Body request, successful empty inline list | Address the body request. No thread reply is due. |
| Same change requested in the body and two threads | Make one correction and explain it in both threads. |
| Follow-up on a previous reply | Address the follow-up at the original root. Explain any alternative or declined change. |
| General question | Reflect the answer in the work and PR record without a routine acknowledgment. |

## Internal data structures and types

Each inline comment has an integer ID, text body and optional integer parent ID (`in_reply_to_id`). The root has no parent. Track the outcome and delivery status per root within the PR.

## Interfaces

Paths are relative to `repos/{owner}/{repo}`. Use the same PR number throughout.

| Direction | Interface | Contract |
| --- | --- | --- |
| In | `gh pr view <n> --json reviews,comments` | Review bodies and general comments. Complete truncated lists separately. |
| In | `GET pulls/{n}/comments` | Retrieve inline comments separately with pagination. |
| Out | `POST pulls/{n}/comments/{root}/replies` | Send a nonempty `body` describing the outcome. |

## Errors and notifications

- **E-01** If a source or page cannot be read, report the PR and missing source and stop before changes. An incomplete list cannot establish zero requests.
- **E-02** If delivery fails or is uncertain, identify the PR, root and failure separately from successful pushes. Check the thread before retrying to avoid duplicates. Keep the round incomplete until delivery is confirmed.
