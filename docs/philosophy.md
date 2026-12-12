# Philosophy

English | [日本語](philosophy.ja.md)

dev-process-kit was built to support the whole software development process, including the parts that spec-driven development (SDD) alone does not cover. It is modeled on the waterfall process that has long been common in Japanese software development: work moves through defined phases, each phase produces documents that are reviewed and signed off, and a change found downstream goes back to the phase it belongs to.

## Wider than SDD

SDD centers on writing the specification first and producing code from it. Real development has phases before and after that.

- Before writing the specification, turn the request into clear requirements—what software is needed.
- Have people agree on the requirements and specification, and do not change them unilaterally afterward.
- When a problem with the specification turns up during implementation, go back upstream to fix it.
- Have people judge, through acceptance testing, whether the result meets the request and works for the business.

dev-process-kit treats everything from filing a request to acceptance testing as one continuous process. It puts a human review and merge at each phase boundary, separating the work the AI carries out from the decisions people make.

## Follow the waterfall phases

The phases move in one direction, from upstream to downstream.

| Phase | Deliverables | Skill | Boundary |
| :--- | :--- | :--- | :--- |
| Request filing | Issue | `dev-process-kit:issue` | — |
| Requirements definition | Requirements document (`requirements.md`) | `dev-process-kit:design` | — |
| Design | Specification (`specification.md`), architecture document (`architecture.md`), test plan (`tests.md`) | `dev-process-kit:design` | Merging the design PR freezes the requirements and specification |
| Implementation and testing | Product code, test code | `dev-process-kit:implement` | — |
| Acceptance testing | GO / NO-GO decision | — (done by a person) | Merging the implementation PR completes the Issue |

### Development starts from an Issue (a request)

Development starts from an Issue. Every request is filed and tracked as an Issue. When the request is recorded in an Issue, people and AI without the conversation history can later pick up from the same place.

An Issue holds only the request, not the requirements. Even parts of the request that are not settled yet are written as a finished request, with the most reasonable content, and are asked about in Issue comments so that work moves on. Deciding what software is needed to answer the request—the requirements and acceptance criteria—happens in the requirements document (`requirements.md`). The requirements document is written in the same design PR as the specification, the architecture document, and the test plan, and all four are agreed together when that PR is merged.

### Requirements definition and design produce four documents

From the request in the Issue, `dev-process-kit:design` defines what software is needed (requirements), how it should behave and be structured to meet those requirements (specification and architecture), and how to verify it (test plan), recording them in four documents.

| Document | Question it answers |
| :--- | :--- |
| Requirements document (`requirements.md`, plus `docs/scenarios/`) | Why, for whom, and what to achieve (business scenarios are separated into `docs/scenarios/SC-XXX-<slug>.md` and indexed in `requirements.md`) |
| Specification (`specification.md`) | What structure, data, and conditions define how this software should behave |
| Architecture document (`architecture.md`, plus `docs/adr/`) | Which structure and constraints realize it, and why (ADRs are separated into `docs/adr/ADR-XXX-<slug>.md` and indexed in `architecture.md`) |
| Test plan (`tests.md`) | What to verify, how far, in which environment, and by which criteria |

Design documents are not a copy of the current code. They record the commitments people made and the reasons behind those decisions. The AI writes them as finished work, not as drafts full of assumptions. Where something is undecided, it picks the most reasonable option, writes it as the specification, and asks people in design PR comments whether that choice is right.

By default the four documents (with `docs/scenarios/` and `docs/adr/` for numbered business scenarios and ADRs, which are never deleted and are updated by status or superseded with cross-references) live in one place. A monorepo can keep a set of the four (with its own `scenarios/` and `adr/`) per service, with a set for the whole repository whose `architecture.md` indexes the others. A document that grows too large to update one section at a time can be split by feature into a directory of the same name, leaving the original file as the index. Either split is made in a design PR that changes only the structure, not the specification.

### Merging the design PR freezes the specification

When a person reviews and merges the design PR, the specification is agreed and frozen. Implementation works only from the frozen specification.

When the code and the design documents disagree, the design documents win, and the difference is treated as a defect in the code. Users check the documents, not the code.

When adopting this process in a repository that already has code, the design documents are still written as finished work, without pending-confirmation markers. Because current behavior read from the code has not yet been agreed on as the specification, the design PR body and comments distinguish it from newly chosen options and ask a person to confirm whether to ratify that behavior as the specification. Before ratification, a mismatch between that description and the code is treated as something to verify, not as a defect in the code. Once the design PR is merged, the documents are authoritative just like any other specification; if a difference from reverse-engineered descriptions turns up later, it is reported as an Issue so that a person with decision authority can decide whether to align the code with the documents or update the specification.

When adopting the process in a repository with existing documentation, or after updating dev-process-kit to a newer version, `dev-process-kit:audit` provides a read-only check that maps existing documentation assets or surfaces gaps against the latest conventions. It never edits files or files Issues itself; a person decides what to address and feeds it into the normal `issue` → `design` → `implement` flow.

### When the specification changes, stop and go back upstream

If a gap or an error in the specification turns up during implementation, the implementation PR does not settle on a provisional specification and carry on. Implementation stops, the user is told, and the specification is fixed in a separate design PR that the user starts with `dev-process-kit:design`. Implementation resumes only after that design PR is merged and the specification is frozen again.

This rework follows the same idea as sending a specification change back to an upstream phase in waterfall. It is also the rule that keeps the AI from rewriting the specification for the convenience of the implementation.

What stops implementation is a change to what is written in the design documents (requirements, software specification, and architecture). The design documents cover up to the software specification and architecture, so details they do not cover (detailed design) are decided during implementation and expressed as unit tests, without stopping. Stopping for every such detail would only add rework.

A specification change that the user asks for in the middle of implementation is not folded into the Issue in progress. That Issue is finished under the frozen specification, and the change goes through design and implementation again as a new Issue, the way a waterfall project finishes the work under way before taking on a change request. The exception is a fatal problem, such as the specification as written losing data, which stops implementation as above.

### One implementation PR per Issue

Each Issue gets exactly one implementation PR. While anything still waits on a human decision, the PR stays in Draft, so that by the time it is merged, the Issue is complete.

An Issue holds one request. Input with several requests that each deliver value on their own becomes several Issues, not one Issue with several PRs or a parent with child Issues; a child read on its own does not say which request it serves. The split is decided by request, not by the amount of work. The issue skill asks before filing such a split, and the design skill stops on an Issue that still holds several requests.

## Tests are defined in test code

Test cases and test procedures are not written as documents; they are defined in test code. Putting as much of the test specification into code as possible lets the same tests run as regression tests on every change.

### Each kind of test has a fixed definition

This plugin defines a five-level test taxonomy—what each level verifies, whether it is required, how it is designed, when it is written, and whether it counts toward coverage. Acceptance testing is outside the scope of `dev-process-kit` and is designed and conducted by the user. Fixing the definitions keeps quality consistent from session to session.

| Test | Required / Condition | Design approach | Collaborators | When to write | Coverage |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Unit test | Required | White-box | May be isolated with test doubles (mocks, stubs) | Before the implementation (TDD) | Measured |
| Module integration test | Required | Black-box: inputs and expected results come from `specification.md` (e.g., parent UI components, feature-level integration) | Inside the app boundary, no test doubles; the real parts are integrated | Usually after the implementation | Measured |
| Software integration test | Only when external dependencies exist | Black-box: external API / boundary behavior from `specification.md` | External service test environments (sandboxes, etc.) | Usually after the implementation | Measured |
| System test | Required | Business scenarios in `docs/scenarios/` become the steps; functional acceptance criteria in `requirements.md` become the verification items (UI / E2E tests, etc.) | Runs on the real configuration | Usually after the implementation | Not measured |
| Acceptance test | Out of scope for `dev-process-kit` | Designed and conducted by the user | — | — | — |

- **Unit tests come before the implementation**: unit tests stand in for detailed design, so writing them first keeps the idea of building downstream from what was decided upstream intact between detailed design and code. The procedure is defined down to splitting work into a TODO list, the Red → Green → Refactor cycle, and the three strategies for getting a test to pass (fake it, obvious implementation, and triangulation).
- **Integration and system tests may come after the implementation**: their expected results are already fixed by the frozen design documents, so writing them afterward does not make them follow the code. Because business scenarios (`docs/scenarios/`) provide the steps and functional acceptance criteria (`requirements.md`) provide the verification items, a system test is unlikely to be wrong as long as the requirements and specification are right.
- **Coverage is measured across unit, module integration, and software integration tests (not system tests)**: black-box integration tests ensure specification coverage alongside white-box unit tests. System tests are excluded from coverage because changing a business scenario's steps to raise code coverage would break traceability against the business scenarios and acceptance criteria.

### Which design document each test level verifies

This plugin decides which design document is verified at which level of testing. Each design level is paired with the verification that checks it.

| Design | Verification |
| :--- | :--- |
| Issue (request) and `requirements.md` (whether the request is met) | Acceptance testing (out of scope for `dev-process-kit`; designed and conducted by the user) |
| Business scenarios in `docs/scenarios/` (steps), functional acceptance criteria in `requirements.md` (verification items), and overall app behavior in `specification.md` | System tests (required; UI / E2E tests, etc.) |
| Non-functional requirements in `requirements.md` | Verification that uses the non-functional targets as pass/fail criteria |
| `specification.md` (feature behavior, business rules, component integration) | Module integration tests (required) |
| `specification.md` (external integration and I/O) | Software integration tests (only when external dependencies exist) |
| `architecture.md` | Structural enforcement and review |
| Detailed design (not documented) | Unit tests (required; TDD) |

- Detailed design is not documented, because it would become a copy of the code that nobody can maintain. Instead, unit tests are written before the implementation so they read as a specification.
- Business rules in the specification are written as tables of inputs and expected results. Tests copy the rows of these tables directly, so people can check the tests against the tables.
- Acceptance testing is outside the scope of `dev-process-kit`; users decide what to test and make the GO / NO-GO decision themselves.

### Kinds of verification in a quality gate, and their order

A quality gate considers the following eight kinds of verification, in this order. This plugin fixes the kinds and the order; the tools, commands, and thresholds are left to `tests.md` and the repository's settings.

1. Format
2. Lint (including type checks and builds)
3. Unit tests
4. Module integration tests
5. Software integration tests (out of scope / skipped when there are no external dependencies)
6. System tests
7. Mutation testing
8. Security verification (static analysis, dependency vulnerability audits, sanitizers)

- **Design decides whether each kind is adopted**: whenever `tests.md` is created or its quality gates change, each of the eight kinds is either adopted, with its tool, criteria, and where the source of truth lives, or ruled out with a reason (when there are no external software dependencies, software integration tests are marked out of scope). Without a list of kinds, mutation testing and security verification drop out without anyone deciding to drop them. Unlike requirements and specifications, users are rarely asked how things should be tested, so the AI researches the repository, proposes the tools and settings, and asks the user to confirm them in the design PR.
- **Implementation never skips a kind silently**: the gates run in this order, and a failure is fixed before moving to the next one. A kind missing from `tests.md` does not stop the implementation, and no new tool is introduced for it. The kind is reported in the PR's verification section as out of scope or unverified, and adding it to `tests.md` is suggested in a PR comment.
- **One kind does not stand in for another**: mutation testing checks whether the tests can catch defects, and security verification checks for vulnerabilities. Passing tests, coverage, or a clean lint run do not replace them.

## What this plugin decides, and what it leaves to you

This plugin decides the flow of the phases and the rules that keep the flow intact. They are not treated as a matter of personal preference that each user can change.

| Decided by this plugin | Left to the repository's conventions and the user's instructions |
| :--- | :--- |
| Requests are filed as Issues | How Issue templates are structured |
| Design is recorded in four design documents under `docs/` | The language the design documents are written in (existing conventions win) |
| Merging the design PR freezes the specification | PR format and templates |
| One implementation PR per Issue | Branch names, how branches are created, and how the integration branch is incorporated |
| The PR stays in Draft while a decision is pending | Coding conventions |
| Problems in the design documents (requirements, specification, or architecture) found during implementation stop it and are fixed in a separate design PR; detailed design is decided in unit tests | Test frameworks and tools |
| Which design document is verified at which level, and the kinds of verification in a quality gate and their order | Tools, commands, and thresholds of quality gates |
| The definition of each kind of test (including TDD for unit tests) | Detailed conventions for writing tests, such as test names |
