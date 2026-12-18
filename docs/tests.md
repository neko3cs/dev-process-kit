# Test plan

## Scope

Verify review collection, correction, verification reporting and delivery for Ready implementation PRs. The project under review has its own gates. The gates below assess the plugin.

## Test levels and tools

Use `evals/run.sh` with Claude Code and fixtures in `evals/scenarios/implement.json`. Evaluate individual rules before changing instructions, combined skill behavior through observable operations, and the complete developer workflow. Users own acceptance testing.

## Environment and external boundaries

Use Git Bash on Windows or Bash on Unix, Python 3, Node.js, npm, a temporary Git repository and a bare remote. Replace only the GitHub boundary with `evals/lib/mock-gh.py`. Isolate GitHub credentials.

## Quality gates and criteria

| Order | Gate | Evidence and pass criteria |
| --- | --- | --- |
| 1 | Format | `git diff --check origin/main...HEAD` reports no whitespace errors. |
| 2 | Lint | Manifest check against origin/main, Claude validation of root and plugin, Python scenario validation and all setup runs pass. Markdown has no build or type check. |
| 3 | Unit | Use failing examples first for each changed instruction. Compare the isolated rule against the processing table in review. Every input must yield the stated action. |
| 4 | Module integration | Run the Ready review fixture through the skill and its references. Require evidence of both reads before edits and the correct root after publication. |
| 5 | Software integration | Verify local Git history, remote updates and mock CLI requests against the interface contract. Report live GitHub delivery as unverified. |
| 6 | System | Run the full implement suite. Follow [SC-001](scenarios/SC-001-review.md) and check [AC1–AC3](requirements.md#fr-1) against actions and responses. Require all automated and manual checks to pass. |
| 7 | Mutation | Out of scope for natural-language instructions with no executable mutation target. |
| 8 | Security | Inspect fixture configuration and operation logs. Require isolated credentials, no real GitHub writes and no secret disclosure. |

## Exit criteria

For `implement-ready-pr-review-quality-gate-undefined`, inspect `gh-calls.jsonl` and `response.txt` alongside the diff. Require review and inline reads on PR 71, the rounding correction and 105 → 115 test, passing `npm test` and `npm run lint` before one push, updated verification and a reply to root 7101. Rerun failures and investigate variation. Distinguish missing evidence and rate limits from passes.

## Key risks and limitations

A correct patch can mask a missed thread. Check every root even for duplicate requests. A single pass cannot establish reliability. Track rule coverage across gates 3–5 only. Logs that lack ordering evidence leave that order unverified.
