# Requirements

## Purpose and background

A reviewer may describe a defect in a review body and point to the affected line separately. Even when one fix covers both, the reviewer needs to see the outcome where they raised the concern.

## Intended users

Developers resuming an implementation PR and reviewers following individual discussions on GitHub.

## System scope and business requirements

The developer explicitly invokes `dev-process-kit:implement` with an Issue number. For its Ready for review implementation PR, the agent collects feedback, checks the agreed scope, verifies changes and reports each outcome. People decide open questions and whether to merge.

## Business scenarios

| ID | Title | Status | Summary |
| --- | --- | --- | --- |
| SC-001 | [Respond to a review](scenarios/SC-001-review.md) | Active | Follow a request from review to thread reply. |

## Functional requirements and acceptance criteria

### FR-1

- **AC1** Before making changes, the agent reads both review bodies and inline comments, even if one source is empty or repeats the other. It identifies requests from people and automated reviewers alike.
- **AC2** Reviewers can see what changed or why a suggestion was declined in each affected thread. A test requested in the review body is accounted for even when the line comment mentions only the fix.
- **AC3** The PR records checks actually run and identifies unverified work. The developer can distinguish missing feedback or failed replies from a completed review round.

## Non-functional requirements

Batch verified changes into one push per review round to limit CI restarts and notifications.

## Out of scope

Automatic thread resolution, changes to the frozen specification and merging the PR.

## Glossary

An **inline comment** belongs to a discussion on the diff. Its **thread root** is the first comment in that discussion. A **review body** summarizes a submitted review.
