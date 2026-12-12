# dev process kit

English | [日本語](README.ja.md)

Software development process skills for AI coding agents; like a spec-driven-development.

dev-process-kit is a plugin that bundles development process skills for AI coding agents, supporting Claude Code, Codex, GitHub Copilot CLI, and Antigravity.

It supports a wider part of the software development process than spec-driven development (SDD): from filing a request to acceptance testing. Modeled on the waterfall process used in Japanese software development, it tracks requests as Issues and freezes the requirements and specification when the design PR is merged, before implementation starts. If a problem with the specification turns up during implementation, work goes back upstream to the design to fix it.

## Skills

Three core skills carry the daily flow—record a request in an Issue, agree on the requirements and specification in design documents, then implement with one PR per Issue—and `audit` supports initial adoption, plugin upgrades, and periodic checks as a read-only entry point.

| Skill | Role |
| :--- | :--- |
| `audit` | Runs a read-only audit of existing documentation, design documents, test/CI setup, and implementation against the latest dev-process-kit conventions, and recommends next actions |
| `issue` | Files a request as a GitHub Issue, following the repository's Issue templates if there are any |
| `design` | Designs an Issue into four documents (`requirements.md`, `specification.md`, `architecture.md`, `tests.md`) plus separated business scenarios (`docs/scenarios/`) and ADRs (`docs/adr/`), and opens a design PR |
| `implement` | Implements from the merged design documents, with one implementation PR per Issue |

This plugin decides which design document is verified at which level of testing, and defines unit, module integration, software integration (when external dependencies exist), and system tests (acceptance testing is left to the user outside this plugin), including writing unit tests before the implementation (test-driven development, TDD), and fixes the eight kinds of verification a quality gate considers and their order. It does not decide PR format, test frameworks and tools, or the commands and thresholds of quality gates; those follow the repository's conventions and the user's instructions. See [Philosophy](docs/philosophy.md) for details.

## Development flow

```mermaid
flowchart TD
    Z["Adoption / upgrade / check"] -.->|"/dev-process-kit:audit"| A[Request]
    A -->|"/dev-process-kit:issue"| B[Issue]
    B -->|"/dev-process-kit:design"| C[Design PR]
    C -->|A person reviews and merges| D[Design documents<br>Requirements & spec agreed and frozen]
    D -->|"/dev-process-kit:implement"| E[Implementation PR]
    E -->|A person runs acceptance tests| G{GO / NO-GO}
    G -->|GO: a person reviews and merges| F[Issue done]
    G -.->|NO-GO| E
    E -.->|Design gap or error found| C
```

See [Getting Started](docs/getting-started.md) for how each step works, and [Philosophy](docs/philosophy.md) for why the flow is shaped this way.

## Install

Install as a plugin on Claude Code, Codex, GitHub Copilot CLI, or Antigravity so that skills are namespaced under `dev-process-kit:` (recommended). See [Getting Started](docs/getting-started.md#1-install) for per-harness install and update commands.

On other harnesses, you can also install the skills directly without the `dev-process-kit:` namespace:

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
