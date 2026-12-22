# dev process kit

English | [日本語](README.ja.md)

**Agree on what to build with your AI coding agent before it writes code. Keep each implementation PR focused on one Issue.**

dev-process-kit is a plugin for Claude Code, Codex, GitHub Copilot CLI, and Antigravity. It gives you two review points. First, agree on the behavior in a design PR. Then check the working software against that agreement in an implementation PR.

## Quick start

1. Open an existing GitHub project with [GitHub CLI](https://cli.github.com/) authenticated. Follow the [install commands for your agent](docs/getting-started.md#1-install).
2. In your agent, run the read-only `dev-process-kit:audit` skill. Enter `$dev-process-kit:audit` in Codex or `/dev-process-kit:audit` in Claude Code or GitHub Copilot CLI. In Antigravity, select the plugin’s `audit` skill by name.
3. Review the findings and suggested next steps. In our sample order app, the audit recommended moving the shipping rule from `doc/api-spec.md` into `docs/specification.md`. The audit leaves files and GitHub Issues untouched.

Ready to [file your first request](docs/getting-started.md#2-file-the-request-as-an-issue)? Each skill runs only when you invoke it by name.

## Development flow

```mermaid
flowchart TD
    A["Optional audit on adoption, upgrade or periodic review"] -.->|Suggested work| B["issue · File a request"]
    B --> C["design · Open a design PR"]
    C --> D["You review and merge to freeze the spec"]
    D --> E["implement · One implementation PR per Issue"]
    E --> F{"Do your acceptance tests pass?"}
    F -->|Yes| G["You review and merge"]
    F -->|Implementation defect| E
    E -.->|Spec problem| H["Stop and start a separate design PR"]
    H --> D
```

## Why two PRs?

Like spec-driven development (SDD), dev-process-kit starts with a written specification. It also defines how a request becomes an Issue, when the spec is frozen, and who decides whether the result meets the business need.

Take **“Make overdue tasks stand out.”** In the design PR, decide whether a task due today counts as overdue and whether completed tasks should be flagged. Suppose you agree to flag only unfinished tasks due before today. Merging that PR gives the implementation and its tests a clear target.

In the implementation PR, **you design and run acceptance tests**. Try yesterday’s unfinished task, one due today, and a completed task from yesterday. Only the first should be flagged. If the code gets this wrong, fix it in the same PR. If the spec itself has a gap, pause implementation and invoke `dev-process-kit:design` for a separate design PR. Resume after it merges.


## Skills

| Skill | Role |
| :--- | :--- |
| `audit` | Runs a read-only audit of existing documentation, design documents, test/CI setup, and implementation against the latest dev-process-kit conventions, and recommends next actions |
| `issue` | Files a request as a GitHub Issue, following the repository's Issue templates if there are any |
| `design` | Designs an Issue into four documents (`requirements.md`, `specification.md`, `architecture.md`, `tests.md`) plus separated business scenarios (`docs/scenarios/`) and ADRs (`docs/adr/`), and opens a design PR |
| `implement` | Implements from the merged design documents, with one implementation PR per Issue |

The plugin defines the test levels and the order of eight quality checks. The agent writes unit tests before implementation. PR format, test tools, commands, and thresholds follow your repository’s conventions and your instructions. See [Philosophy](docs/philosophy.md).

## Install

Follow the [install and update instructions for your agent](docs/getting-started.md#1-install) to keep the `dev-process-kit:` namespace. On other harnesses, install the skills directly without the namespace.

```sh
npx skills add neko3cs/dev-process-kit
```

## Documentation

| Document | Contents |
| :--- | :--- |
| [Getting Started](docs/getting-started.md) | From installation to taking one request through Issue → design PR → implementation PR |
| [Philosophy](docs/philosophy.md) | Why the work follows waterfall phases, and what this plugin decides and leaves to you |
| [Skill reference](docs/skills.md) | What `audit`, `issue`, `design`, and `implement` read, produce, and do not do |

## License

[MIT](LICENSE), except for [the talk summary](plugins/dev-process-kit/skills/implement/references/tdd-bootcamp-2020-wada.md) used as background for unit tests. That file summarizes a third-party talk, and its content belongs to the speaker and the organizer.
