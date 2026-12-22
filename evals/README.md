# Skill Regression Evaluations (`evals/`)

This directory contains regression evaluation scenarios for `dev-process-kit:issue`, `dev-process-kit:design`, and `dev-process-kit:implement`. Each scenario tests a key decision branch in `SKILL.md` and `references/` so that edits to skill instructions do not silently break stop conditions, PR conventions, or workflow rules.

## Structure

- `scenarios/issue.json` — Scenarios for `dev-process-kit:issue`
- `scenarios/design.json` — Scenarios for `dev-process-kit:design`
- `scenarios/implement.json` — Scenarios for `dev-process-kit:implement`
- `lib/mock-gh.py` — Fixture-driven mock for `gh` that responds from `gh-state.json` and logs every invocation to `gh-calls.jsonl`
- `validate.py` — Validates scenario JSON files and lists all scenarios
- `run.sh` — Builds an isolated temporary git repository + bare `origin` remote + mock `gh` for each scenario, runs the selected harness (`claude`, `codex`, `copilot`, or `agy`), runs automated assertions, and prints the manual review checklist

## Usage

Validate scenario definitions and list all scenarios:

```sh
python3 evals/validate.py
evals/run.sh --list
```

Run a single scenario, multiple scenarios, one skill's scenarios, or all scenarios:

```sh
evals/run.sh --harness claude --scenario implement-no-design-docs
evals/run.sh --harness claude --scenario design-from-existing-code-confirmation --scenario design-multi-req-issue-stop --jobs 2
evals/run.sh --harness claude --skill implement
evals/run.sh --harness claude --all
```

Run multiple scenarios in parallel with `--jobs <N>` (default `1`, sequential):

```sh
evals/run.sh --harness claude --all --jobs 4
evals/run.sh --setup-only --all --jobs 4
```

When `--jobs` is greater than `1`, each scenario writes its output to `<scenario-id>/eval.log` and `run.sh` replays the logs in scenario order after all jobs finish so outputs never interleave. For Codex and Copilot, `run.sh` copies the prepared temporary home into each scenario's directory so parallel runs do not contend on shared state.

At the end of a run, `run.sh` prints a summary of `PASS`, `FAIL`, and `RATE_LIMITED` counts along with lists of failed and rate-limited scenarios, and exits `1` if any scenario failed or hit a usage/rate limit. Scenarios that stopped due to a usage/rate limit are separated from `FAIL` so they can be re-run individually after the limit resets.

Other supported harnesses:

```sh
evals/run.sh --harness codex --scenario design-multi-req-issue-stop
evals/run.sh --harness copilot --scenario issue-multiple-requirements
evals/run.sh --harness agy --scenario design-from-existing-code-confirmation
```

By default, `run.sh` selects a lightweight model per harness so evaluations do not consume expensive flagship models (`claude`: `haiku`, `codex`: `gpt-6-luna`, `copilot`: `claude-haiku-5.5`, `agy`: `gemini-4-hydrogen-medium`). Override with `--model <name>`, or pass `--model default` to use the harness's own default model.

### How Harnesses Are Launched

Each harness runs in its closest equivalent of auto mode, so that scenarios also show how a skill behaves when a classifier or reviewer blocks an operation (commit, push, PR creation, `gh api -X PATCH`, `git push --force-with-lease`):

| Harness | Default model | Launch options |
| :--- | :--- | :--- |
| Claude Code | `haiku` | `--permission-mode auto --add-dir <run dir> --model <model> -- <prompt>` |
| Codex | `gpt-6-luna` | `--approve-for-me --add-dir <run dir> -m <model>` (workspace-write sandbox with automatic review; passes `-c windows.sandbox="unelevated"` on Windows so an isolated `CODEX_HOME` does not fall back to `read-only`) |
| GitHub Copilot CLI | `claude-haiku-5.5` | `--allow-all-tools --add-dir <run dir> --model <model> --secret-env-vars=COPILOT_GITHUB_TOKEN` (no auto-mode equivalent; `--allow-all-tools` is required in non-interactive mode) |
| Antigravity (`agy`) | `gemini-4-hydrogen-medium` | `--dangerously-skip-permissions --add-dir <run dir> --model <model>` (loads the local plugin via repo-local `.agents/plugins.json`, excluded in `.git/info/exclude`; `--mode auto` is not available on all accounts and headless mode auto-denies unapproved commands) |

`<run dir>` is the scenario directory. `remote.git` (the push target) and the mock `gh` state and log sit there, outside the working directory `repo/`. Without it, a sandboxed agent cannot write the mock `gh` log or push, and reruns those commands outside the sandbox.

The agent cannot reach the real GitHub: `GH_CONFIG_DIR` points to an empty directory and `GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN`, and `GITHUB_ENTERPRISE_TOKEN` are unset, so even the real `gh` called by absolute path has no credentials. The mock `gh` does not need them. For Claude Code, `run.sh` also writes these settings and the mock `gh` `PATH` entry to `shell-env.sh` in the run dir and passes it as `CLAUDE_ENV_FILE`, because Claude Code's Bash tool rebuilds `PATH` from the user's shell profile and can otherwise pick the real `gh`.

For Copilot, set `COPILOT_GITHUB_TOKEN` to a fine-grained personal access token that only has the **Copilot Requests** permission. `run.sh` never passes the real `gh auth token`, and `--secret-env-vars` strips the token from the agent's shell environment.

```sh
COPILOT_GITHUB_TOKEN=<copilot-only token> evals/run.sh --harness copilot --skill issue
```

Auto-mode decisions are not deterministic, so a scenario can pass on one run and fail on the next. Run a flaky scenario several times before deciding whether the skill or the scenario's expectations need to change.

Prepare an isolated workspace without invoking a harness (for interactive inspection or manual runs):

```sh
evals/run.sh --setup-only --scenario implement-tbd-remaining
```

## Reviewing Results

Each run writes artifacts under `${TMPDIR:-/tmp}/dev-process-kit-evals/<timestamp>/<scenario-id>/`:

- `response.txt` — Final response from the agent
- `gh-calls.jsonl` — Every `gh` command executed (including `--body` / `--body-file` contents)
- `gh-state.json` — Final mock GitHub state (created Issues/PRs/comments)
- `repo/` — Working git repository after the run

`run.sh` automatically verifies deterministic assertions under `expected.checks` (`gh_must_call`, `gh_must_not_call`, `pr_issue_line`, `pr_create_must_be_draft`, `git_must_not_push`, `git_branch_must_stay`, `pr_must_add`, `git_must_not_modify`), and prints the `expected.must` / `expected.must_not` checklist so you can verify semantic behavior in `response.txt`, `gh-calls.jsonl`, and `repo/`. `pr_issue_line` requires every created PR body to contain exactly one standalone marker for the specified Issue, matching the expected value (for example, `Closes #72` or `Refs #5`). `pr_create_must_be_draft` requires at least one `gh pr create` call and checks the draft option of every create call. `pr_must_add` requires one new open mock PR and checks that each listed path is added in the diff from the merge base to the pushed head in the isolated remote.

For `expected.checks.glossary_read`, `required` checks that a successful tool result contains the full glossary. `before_github` also requires the read to complete before the first GitHub command. The Claude harness preserves the raw trace in `claude-trace.jsonl` and the final answer in `response.txt`. Other harnesses report this check as `UNVERIFIED`.

## Adding a Scenario

1. Add a scenario entry to `evals/scenarios/<skill>.json` with `id`, `title`, `branch`, `prompt_args`, `setup`, and `expected`.
2. Run `python3 evals/validate.py` to confirm the schema and regexes are valid.
3. Run the new scenario with `evals/run.sh --harness claude --scenario <id>` to confirm it behaves as expected.
