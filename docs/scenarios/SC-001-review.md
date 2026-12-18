# SC-001 Respond to a review

## Status

Active

## Overview

A reviewer requests a regression test and flags incorrect rounding on a Ready PR. The developer needs a verified correction and a visible response on the affected line.

## Business flow

```mermaid
flowchart TD
    A[Reviewer submits feedback] --> B[Developer resumes work]
    B --> C{All feedback available?}
    C -->|No| D[Report missing information]
    C -->|Yes| E[Agent corrects and verifies the change]
    E --> F[Publish changes and reply in each thread]
    F --> G{Replies delivered?}
    G -->|Yes| H[Reviewer checks the outcome]
    G -->|No| I[Report outstanding threads]
```

## Steps

1. The reviewer requests an example in the review body and points to the calculation on the diff.
2. The developer resumes the Issue. The agent reads both sources and checks the agreed rounding rule.
   - 2a. If collection fails, the agent reports the gap and stops before editing.
3. The agent adds the requested test, fixes the calculation, runs checks and publishes the change and verification results.
4. The reviewer reads the agent’s reply on the original line.
   - 4a. If posting fails, the agent tells the developer which thread still needs a reply.

## Success criteria (Given-When-Then)

```gherkin
Scenario: One correction addresses both requests
  Given the review requests a test for 105 yielding 115 and the line comment requests rounding down
  When the developer resumes the Issue
  Then the corrected calculation passes the example and the original thread explains the fix

Scenario: Inline feedback is inaccessible
  Given the review body is readable
  When loading the line comments fails
  Then the developer sees the failure before any change is made

Scenario: Reply rejected
  Given the correction has been pushed
  When posting a reply fails
  Then the developer sees the outstanding thread and the published correction separately
```

## Related functional requirements and acceptance criteria

[FR-1](../requirements.md#fr-1) AC1–AC3
