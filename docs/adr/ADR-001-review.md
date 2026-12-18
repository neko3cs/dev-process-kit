# ADR-001 Review sources

## Status

Accepted

## Decision

Require independent reads of review bodies and inline discussions. Preserve the root of each discussion through verification and publication.

## Context

A summary can describe the correct fix without identifying any reply target. Several threads can refer to the same defect.

## Consequences

An extra read is required even for zero threads. Each correction can be traced to all discussions it addresses.

## Alternatives considered

Looking up threads only when the review mentions a line misses standalone inline requests. Matching text or line numbers can conflate distinct discussions.
