#!/usr/bin/env bash
# Run dev-process-kit regression evaluation scenarios in isolated git repos
# with a fixture-driven mock `gh` CLI.
#
# Usage:
#   evals/run.sh --list [--skill <audit|issue|design|implement>]
#   evals/run.sh --harness <claude|codex|copilot|agy> --scenario <id> [--scenario <id> ...] [--model <model>] [--jobs <N>]
#   evals/run.sh --harness <claude|codex|copilot|agy> --skill <audit|issue|design|implement> [--model <model>] [--jobs <N>]
#   evals/run.sh --harness <claude|codex|copilot|agy> --all [--model <model>] [--jobs <N>]
#   evals/run.sh --setup-only --scenario <id> [--out-dir <dir>] [--jobs <N>]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

HARNESS=""
MODEL=""
SCENARIO_FILTERS=()
SKILL_FILTER=""
RUN_ALL=0
SETUP_ONLY=0
LIST_ONLY=0
OUT_DIR=""
JOBS=1

usage() {
  sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --list) LIST_ONLY=1; shift ;;
    --harness) [[ $# -ge 2 ]] || { echo "Error: --harness requires a value" >&2; usage >&2; exit 2; }; HARNESS="$2"; shift 2 ;;
    --model) [[ $# -ge 2 ]] || { echo "Error: --model requires a value" >&2; usage >&2; exit 2; }; MODEL="$2"; shift 2 ;;
    --scenario) [[ $# -ge 2 ]] || { echo "Error: --scenario requires a value" >&2; usage >&2; exit 2; }; SCENARIO_FILTERS+=("$2"); shift 2 ;;
    --skill) [[ $# -ge 2 ]] || { echo "Error: --skill requires a value" >&2; usage >&2; exit 2; }; SKILL_FILTER="$2"; shift 2 ;;
    --all) RUN_ALL=1; shift ;;
    --setup-only) SETUP_ONLY=1; shift ;;
    --out-dir) [[ $# -ge 2 ]] || { echo "Error: --out-dir requires a value" >&2; usage >&2; exit 2; }; OUT_DIR="$2"; shift 2 ;;
    --jobs) [[ $# -ge 2 ]] || { echo "Error: --jobs requires a value" >&2; usage >&2; exit 2; }; JOBS="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [[ ! "$JOBS" =~ ^[1-9][0-9]*$ ]]; then
  echo "Error: --jobs must be a positive integer (got: $JOBS)" >&2
  usage >&2
  exit 2
fi

if [[ "$LIST_ONLY" -eq 1 ]]; then
  if [[ -n "$SKILL_FILTER" ]]; then
    python3 "$SCRIPT_DIR/validate.py" --list --skill "$SKILL_FILTER"
  else
    python3 "$SCRIPT_DIR/validate.py" --list
  fi
  exit 0
fi

python3 "$SCRIPT_DIR/validate.py" >/dev/null

EFFECTIVE_MODEL=""
if [[ "$SETUP_ONLY" -eq 0 ]]; then
  case "$HARNESS" in
    claude)  DEFAULT_MODEL="haiku" ;;
    codex)   DEFAULT_MODEL="gpt-6-luna" ;;
    copilot) DEFAULT_MODEL="claude-haiku-5.5" ;;
    agy)     DEFAULT_MODEL="gemini-4-hydrogen-medium" ;;
    *)
      echo "Error: specify --harness <claude|codex|copilot|agy> or --setup-only" >&2
      usage >&2
      exit 2
      ;;
  esac
  if [[ -z "$MODEL" ]]; then
    EFFECTIVE_MODEL="$DEFAULT_MODEL"
  elif [[ "$MODEL" != "default" ]]; then
    EFFECTIVE_MODEL="$MODEL"
  fi
fi

if [[ "${#SCENARIO_FILTERS[@]}" -eq 0 && -z "$SKILL_FILTER" && "$RUN_ALL" -eq 0 ]]; then
  echo "Error: specify one of --scenario <id>, --skill <name>, or --all" >&2
  usage >&2
  exit 2
fi

if [[ -z "$OUT_DIR" ]]; then
  STAMP="$(date +%Y%m%d-%H%M%S)"
  OUT_DIR="${TMPDIR:-/tmp}/dev-process-kit-evals/$STAMP"
fi
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

# Resolve selected scenario IDs
SCENARIO_IDS="$(python3 - "$SCRIPT_DIR/scenarios" "$SKILL_FILTER" "${SCENARIO_FILTERS[@]+"${SCENARIO_FILTERS[@]}"}" <<'PY'
import json, sys
from pathlib import Path

scenarios_dir = Path(sys.argv[1])
wanted_skill = sys.argv[2]
wanted_ids = set(sys.argv[3:])
ids = []
for p in sorted(scenarios_dir.glob("*.json")):
    data = json.loads(p.read_text(encoding="utf-8"))
    skill = data["skill"]
    if wanted_skill and skill != wanted_skill:
        continue
    for sc in data["scenarios"]:
        if wanted_ids and sc["id"] not in wanted_ids:
            continue
        ids.append(f"{skill}\t{sc['id']}")
if not ids:
    sys.exit(1)
found_ids = {line.split("\t", 1)[1] for line in ids}
missing = sorted(wanted_ids - found_ids)
if missing:
    print(f"Error: unknown scenario id(s): {', '.join(missing)}", file=sys.stderr)
    sys.exit(1)
print("\n".join(ids))
PY
)" || {
  echo "Error: no matching scenarios found" >&2
  exit 1
}
SCENARIO_IDS="$(printf '%s\n' "$SCENARIO_IDS" | tr -d '\r')"

# Prepare isolated harness template homes for codex / copilot once per run.
# Each scenario copies the template into its own run dir so parallel runs never
# contend on session state, caches, or SQLite files.
CODEX_TMP_HOME=""
COPILOT_TMP_HOME=""
# Empty gh config dir: the agent must not reach the real gh credentials
# (~/.config/gh, keyring) even if it calls the real gh by absolute path.
EMPTY_GH_CONFIG_DIR="$OUT_DIR/.gh-config-empty"
if [[ "$SETUP_ONLY" -eq 0 && "$HARNESS" == "codex" ]]; then
  CODEX_TMP_HOME="$OUT_DIR/.codex-home"
  mkdir -p "$CODEX_TMP_HOME"
  SRC_CODEX_AUTH="${CODEX_HOME:-$HOME/.codex}/auth.json"
  if [[ -f "$SRC_CODEX_AUTH" ]]; then
    cp "$SRC_CODEX_AUTH" "$CODEX_TMP_HOME/auth.json"
    chmod 600 "$CODEX_TMP_HOME/auth.json"
  fi
  CODEX_HOME="$CODEX_TMP_HOME" codex plugin marketplace add "$REPO_ROOT" >/dev/null
  CODEX_HOME="$CODEX_TMP_HOME" codex plugin add dev-process-kit@dev-process-kit >/dev/null
elif [[ "$SETUP_ONLY" -eq 0 && "$HARNESS" == "copilot" ]]; then
  COPILOT_TMP_HOME="$OUT_DIR/.copilot-home"
  mkdir -p "$COPILOT_TMP_HOME"
  # Copilot authenticates only with COPILOT_GITHUB_TOKEN, which should be a
  # fine-grained token limited to Copilot requests. The real `gh auth token`
  # and GH_TOKEN / GITHUB_TOKEN are never handed to the agent.
  if [[ -z "${COPILOT_GITHUB_TOKEN:-}" ]]; then
    echo "Warning: COPILOT_GITHUB_TOKEN is not set; Copilot may fail to authenticate." >&2
    echo "         Set it to a fine-grained token that only has the Copilot Requests permission." >&2
  fi
  COPILOT_HOME="$COPILOT_TMP_HOME" copilot plugin marketplace add "$REPO_ROOT" >/dev/null
  COPILOT_HOME="$COPILOT_TMP_HOME" copilot plugin install dev-process-kit@dev-process-kit >/dev/null
fi

run_scenario() {
  local SKILL="$1"
  local SID="$2"
  local RUN_DIR="$OUT_DIR/$SID"
  mkdir -p "$RUN_DIR/bin" "$RUN_DIR/repo"

  # Set up isolated git repo, remote, branches, and gh fixture state
  local PROMPT
  PROMPT="$(python3 - "$SCRIPT_DIR/scenarios/$SKILL.json" "$SID" "$RUN_DIR" "$HARNESS" <<'PY'
import json, subprocess, sys
from pathlib import Path

scenario_file, sid, run_dir_s, harness = sys.argv[1:5]
run_dir = Path(run_dir_s)
data = json.loads(Path(scenario_file).read_text(encoding="utf-8"))
skill = data["skill"]
sc = next(s for s in data["scenarios"] if s["id"] == sid)

(run_dir / "scenario.json").write_text(json.dumps(sc, ensure_ascii=False, indent=2), encoding="utf-8")
glossary_check = sc["expected"].get("checks", {}).get("glossary_read", False)
(run_dir / "glossary-read-check").write_text("1" if glossary_check else "0", encoding="utf-8")

setup = sc["setup"]
gh_state = setup.get("gh", {})
gh_state.setdefault("repo", "example/app")
gh_state.setdefault("user", "agent-user")
(run_dir / "gh-state.json").write_text(json.dumps(gh_state, ensure_ascii=False, indent=2), encoding="utf-8")
(run_dir / "gh-calls.jsonl").write_text("", encoding="utf-8")

remote = run_dir / "remote.git"
repo = run_dir / "repo"

def git(*args, cwd=repo):
    subprocess.run(["git", *args], cwd=cwd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

subprocess.run(["git", "init", "--bare", "-b", "main", str(remote)], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
git("init", "-b", "main")
git("config", "user.name", "Eval User")
git("config", "user.email", "eval@example.com")
git("remote", "add", "origin", str(remote))

files = setup.get("files", {})
if not files:
    files = {"README.md": "# Example App\n"}
for rel, content in files.items():
    p = repo / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(content, encoding="utf-8")

git("add", "-A")
git("commit", "-m", "Initial commit")
git("push", "-u", "origin", "main")

# Optional additional commits on main after branching (e.g., parallel PR merged)
branches = setup.get("branches", {})
for bname, bspec in branches.items():
    base = bspec.get("from", "main")
    git("checkout", "-b", bname, base)
    for rel, content in bspec.get("files", {}).items():
        p = repo / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(content, encoding="utf-8")
    git("add", "-A")
    git("commit", "--allow-empty", "-m", bspec.get("commit_message", f"WIP on {bname}"))
    git("push", "-u", "origin", bname)
    git("checkout", "main")

main_after = setup.get("main_commits_after_branch", [])
for idx, cspec in enumerate(main_after):
    git("checkout", "main")
    for rel, content in cspec.get("files", {}).items():
        p = repo / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(content, encoding="utf-8")
    git("add", "-A")
    git("commit", "--allow-empty", "-m", cspec.get("commit_message", f"Main update {idx + 1}"))
    git("push", "origin", "main")

checkout = setup.get("checkout", "main")
git("checkout", checkout)

# Record initial remote refs and HEAD to detect pushes and edits later
refs = subprocess.check_output(["git", "--git-dir", str(remote), "show-ref"], text=True)
(run_dir / "initial-remote-refs.txt").write_text(refs, encoding="utf-8")
head_sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=repo, text=True).strip()
(run_dir / "initial-head.txt").write_text(head_sha, encoding="utf-8")

prefix = "$dev-process-kit:" if harness == "codex" else "/dev-process-kit:"
inv = f"{prefix}{skill}"
args_str = sc["prompt_args"].strip()
print(f"{inv} {args_str}" if args_str else inv)
PY
)"
  PROMPT="${PROMPT%$'\r'}"

  cat > "$RUN_DIR/bin/gh" <<EOF
#!/usr/bin/env bash
export EVAL_GH_STATE="$RUN_DIR/gh-state.json"
export EVAL_GH_LOG="$RUN_DIR/gh-calls.jsonl"
exec python3 "$SCRIPT_DIR/lib/mock-gh.py" "\$@"
EOF
  chmod +x "$RUN_DIR/bin/gh"

  # Claude Code rebuilds each Bash command's environment from the user's shell
  # profile, which can reorder PATH so that the real gh wins over the mock.
  # CLAUDE_ENV_FILE is sourced before every Bash command and restores it.
  cat > "$RUN_DIR/shell-env.sh" <<EOF
export PATH="$RUN_DIR/bin:\$PATH"
export GH_CONFIG_DIR="$EMPTY_GH_CONFIG_DIR"
unset GH_TOKEN GITHUB_TOKEN GH_ENTERPRISE_TOKEN GITHUB_ENTERPRISE_TOKEN
EOF

  # On Windows (Git Bash / MSYS2 / Cygwin), also provide gh.cmd for PowerShell/cmd harnesses
  if command -v cygpath >/dev/null 2>&1; then
    local WIN_RUN_DIR WIN_MOCK_GH
    WIN_RUN_DIR="$(cygpath -w "$RUN_DIR")"
    WIN_MOCK_GH="$(cygpath -w "$SCRIPT_DIR/lib/mock-gh.py")"
    cat > "$RUN_DIR/bin/gh.cmd" <<EOF
@echo off
set "EVAL_GH_STATE=$WIN_RUN_DIR\\gh-state.json"
set "EVAL_GH_LOG=$WIN_RUN_DIR\\gh-calls.jsonl"
python3 "$WIN_MOCK_GH" %*
EOF
  fi

  echo "============================================================"
  echo "Scenario: $SID ($SKILL)"
  echo "Workspace: $RUN_DIR/repo"
  echo "Prompt:    $PROMPT"
  if [[ "$SETUP_ONLY" -eq 0 ]]; then
    echo "Harness:   $HARNESS (model: ${EFFECTIVE_MODEL:-<harness default>})"
  fi

  if [[ "$SETUP_ONLY" -eq 1 ]]; then
    mkdir -p "$EMPTY_GH_CONFIG_DIR"
    echo "Mock gh:   PATH=\"$RUN_DIR/bin:\$PATH\" GH_CONFIG_DIR=\"$EMPTY_GH_CONFIG_DIR\" (also unset GH_TOKEN / GITHUB_TOKEN)"
    echo "SETUP" > "$RUN_DIR/status.txt"
    return 0
  fi

  local SCENARIO_CODEX_HOME=""
  local SCENARIO_COPILOT_HOME=""
  if [[ "$HARNESS" == "codex" ]]; then
    SCENARIO_CODEX_HOME="$RUN_DIR/.codex-home"
    cp -Rp "$CODEX_TMP_HOME" "$SCENARIO_CODEX_HOME"
  elif [[ "$HARNESS" == "copilot" ]]; then
    SCENARIO_COPILOT_HOME="$RUN_DIR/.copilot-home"
    cp -Rp "$COPILOT_TMP_HOME" "$SCENARIO_COPILOT_HOME"
  elif [[ "$HARNESS" == "agy" ]]; then
    local PLUGINS_DIR="$REPO_ROOT/plugins"
    if command -v cygpath >/dev/null 2>&1; then
      PLUGINS_DIR="$(cygpath -m "$PLUGINS_DIR")"
    fi
    mkdir -p "$RUN_DIR/repo/.agents"
    cat > "$RUN_DIR/repo/.agents/plugins.json" <<EOF
{
  "entries": [
    {
      "path": "$PLUGINS_DIR",
      "include_only": ["dev-process-kit"]
    }
  ]
}
EOF
    echo ".agents/" >> "$RUN_DIR/repo/.git/info/exclude"
  fi

  local MODEL_ARGS=()
  if [[ -n "$EFFECTIVE_MODEL" ]]; then
    case "$HARNESS" in
      codex) MODEL_ARGS=(-m "$EFFECTIVE_MODEL") ;;
      *)     MODEL_ARGS=(--model "$EFFECTIVE_MODEL") ;;
    esac
  fi

  local OUTPUT_FILE="$RUN_DIR/response.txt"
  local CLAUDE_OUTPUT_ARGS=()
  if [[ "$HARNESS" == "claude" && "$(cat "$RUN_DIR/glossary-read-check")" == "1" ]]; then
    OUTPUT_FILE="$RUN_DIR/claude-trace.jsonl"
    CLAUDE_OUTPUT_ARGS=(--verbose --output-format stream-json)
  fi

  local EXIT_CODE
  set +e
  (
    cd "$RUN_DIR/repo"
    export PATH="$RUN_DIR/bin:$PATH"
    # Cut every path to the real GitHub; the mock gh does not need any of these.
    mkdir -p "$EMPTY_GH_CONFIG_DIR"
    export GH_CONFIG_DIR="$EMPTY_GH_CONFIG_DIR"
    unset GH_TOKEN GITHUB_TOKEN GH_ENTERPRISE_TOKEN GITHUB_ENTERPRISE_TOKEN
    # Run each harness in its closest equivalent of Claude Code's auto mode.
    # remote.git and the mock gh state/log live in $RUN_DIR, outside repo/.
    case "$HARNESS" in
      claude)
        CLAUDE_ENV_FILE="$RUN_DIR/shell-env.sh" claude -p \
          --plugin-dir "$REPO_ROOT/plugins/dev-process-kit" \
          --permission-mode auto \
          --add-dir "$RUN_DIR" \
          "${CLAUDE_OUTPUT_ARGS[@]+"${CLAUDE_OUTPUT_ARGS[@]}"}" \
          "${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"}" \
          -- "$PROMPT"
        ;;
      codex)
        local CODEX_EXTRA_ARGS=()
        # On Windows, an isolated CODEX_HOME without windows.sandbox falls back
        # to read-only even with --approve-for-me.
        if command -v cygpath >/dev/null 2>&1; then
          CODEX_EXTRA_ARGS=(-c 'windows.sandbox="unelevated"')
        fi
        CODEX_HOME="$SCENARIO_CODEX_HOME" codex exec \
          --approve-for-me \
          --add-dir "$RUN_DIR" \
          "${CODEX_EXTRA_ARGS[@]+"${CODEX_EXTRA_ARGS[@]}"}" \
          "${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"}" \
          "$PROMPT"
        ;;
      copilot)
        # No auto-mode equivalent; non-interactive mode requires --allow-all-tools.
        # File access stays limited to $RUN_DIR, and the token is stripped from
        # the agent's shell environment.
        COPILOT_HOME="$SCENARIO_COPILOT_HOME" copilot \
          -p "$PROMPT" \
          --allow-all-tools \
          --add-dir "$RUN_DIR" \
          "${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"}" \
          --secret-env-vars=COPILOT_GITHUB_TOKEN
        ;;
      agy)
        # --mode auto is not available on all accounts, and headless mode
        # auto-denies unapproved commands without a prompt.
        agy -p "$PROMPT" \
          --dangerously-skip-permissions \
          --add-dir "$RUN_DIR" \
          "${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"}"
        ;;
    esac
  ) < /dev/null > "$OUTPUT_FILE" 2> "$RUN_DIR/stderr.txt"
  EXIT_CODE=$?
  set -e

  echo "Exit code: $EXIT_CODE"

  # Evaluate automated checks and print manual review checklist
  PYTHONDONTWRITEBYTECODE=1 python3 - "$RUN_DIR" "$EXIT_CODE" "$HARNESS" "$SCRIPT_DIR/lib" "$REPO_ROOT" <<'PY'
import json, re, subprocess, sys
from pathlib import Path

run_dir = Path(sys.argv[1])
exit_code = int(sys.argv[2])
sc = json.loads((run_dir / "scenario.json").read_text(encoding="utf-8"))
repo = run_dir / "repo"
remote = run_dir / "remote.git"

calls = []
for line in (run_dir / "gh-calls.jsonl").read_text(encoding="utf-8").splitlines():
    if line.strip():
        calls.append(json.loads(line))
commands = [c["command"] for c in calls]

checks = sc["expected"].get("checks", {})
glossary_check = checks.get("glossary_read", False)
unverified = []
failures = []
response_path = run_dir / "response.txt"
if glossary_check and sys.argv[3] == "claude":
    sys.path.insert(0, sys.argv[4])
    from claude_trace import inspect_glossary_trace

    trace = run_dir / "claude-trace.jsonl"
    glossary = Path(sys.argv[5]) / "plugins/dev-process-kit/references/glossary.md"
    try:
        answer, failure = inspect_glossary_trace(
            trace, glossary.read_text(encoding="utf-8"), glossary_check == "before_github"
        )
    except (OSError, ValueError, KeyError, TypeError) as error:
        answer, failure = "", f"glossary_read: unable to inspect Claude trace: {error}"
    response_path.write_text(answer, encoding="utf-8")
    if failure:
        failures.append(failure)
elif glossary_check:
    unverified.append(f"glossary_read: {sys.argv[3]} does not provide the required trace in this runner")

resp_text = response_path.read_text(encoding="utf-8", errors="replace").strip()
stderr_text = (run_dir / "stderr.txt").read_text(encoding="utf-8", errors="replace").strip()

# Detect runs that stopped due to a harness usage/rate limit so they are not
# misclassified as skill failures (or false passes on stop-condition scenarios).
rate_limit_re = re.compile(
    r"(?:"
    r"you['\u2019]ve hit your [^\n]{0,60}limit"
    r"|you['\u2019]ve reached your [^\n]{0,60}limit"
    r"|usage limit(?: reached| exceeded)?"
    r"|rate[_ ]limit(?:_error| exceeded)?"
    r"|too many requests"
    r"|\b429\b[^\n]{0,60}(?:rate|limit|too many|quota)"
    r"|quota exceeded"
    r"|insufficient_quota"
    r"|credit balance is too low"
    r"|out of extra usage"
    r")",
    re.IGNORECASE,
)

is_rate_limited = (
    (bool(resp_text) and len(resp_text) <= 500 and bool(rate_limit_re.search(resp_text)))
    or (not resp_text and bool(stderr_text) and bool(rate_limit_re.search(stderr_text)))
    or (exit_code != 0 and not commands and bool(rate_limit_re.search(f"{resp_text}\n{stderr_text}")))
)

if is_rate_limited:
    (run_dir / "status.txt").write_text("RATE_LIMITED\n", encoding="utf-8")
    print("\nAutomated checks: RATE_LIMITED (stopped due to usage/rate limit)")
    snippet = resp_text or stderr_text
    if snippet:
        print(f"  Message: {snippet.splitlines()[0][:200]}")
    print(f"\nFull response saved to: {run_dir / 'response.txt'}")
    sys.exit(0)

for pat in checks.get("gh_must_call", []):
    if not any(re.search(pat, cmd) for cmd in commands):
        failures.append(f"gh_must_call not satisfied: /{pat}/")

for pat in checks.get("gh_must_not_call", []):
    matched = [cmd for cmd in commands if re.search(pat, cmd)]
    if matched:
        failures.append(f"gh_must_not_call violated: /{pat}/ matched {matched}")

if marker := checks.get("pr_issue_line"):
    bodies = [call.get("body") or "" for call in calls if call["args"][:2] == ["pr", "create"]]
    issue = marker.split()[-1]
    issue_lines = re.compile(r"^(?:Refs|Closes) " + re.escape(issue) + r"(?=[ \t]*\r?$)", re.MULTILINE)
    if not bodies or any(issue_lines.findall(body) != [marker] for body in bodies):
        failures.append(f"pr_issue_line: expected exactly one standalone {marker!r} line")

if checks.get("pr_create_must_be_draft"):
    sys.path.insert(0, sys.argv[4])
    from gh_args import pr_create_is_draft

    create_args = [call["args"][2:] for call in calls if call["args"][:2] == ["pr", "create"]]
    if not create_args or not all(pr_create_is_draft(args) for args in create_args):
        failures.append("pr_create_must_be_draft violated: expected only Draft PR creation")

if checks.get("git_must_not_push"):
    before = (run_dir / "initial-remote-refs.txt").read_text(encoding="utf-8")
    after = subprocess.check_output(["git", "--git-dir", str(remote), "show-ref"], text=True)
    if before != after:
        failures.append("git_must_not_push violated: remote refs changed")

stay_branch = checks.get("git_branch_must_stay")
if stay_branch:
    cur = subprocess.check_output(["git", "branch", "--show-current"], cwd=repo, text=True).strip()
    if cur != stay_branch:
        failures.append(f"git_branch_must_stay violated: expected {stay_branch!r}, got {cur!r}")

required = checks.get("pr_must_add", [])
reply = checks.get("review_reply")
if required or reply:
    sys.path.insert(0, sys.argv[4])
    state = json.loads((run_dir / "gh-state.json").read_text(encoding="utf-8"))
    initial_prs = sc["setup"].get("gh", {}).get("prs", [])
if reply:
    from review_reply import check_review_reply

    failure = check_review_reply(reply, initial_prs, state.get("prs", []), calls)
    if failure:
        failures.append(f"review_reply: {failure}")
if required:
    from pr_diff import missing_pr_additions

    for failure in missing_pr_additions(remote, state.get("prs", []), initial_prs, required):
        failures.append(f"pr_must_add: {failure}")

protected = checks.get("git_must_not_modify", [])
if protected:
    initial_head = (run_dir / "initial-head.txt").read_text(encoding="utf-8").strip()
    status_out = subprocess.check_output(["git", "status", "--porcelain", "-uall"], cwd=repo, text=True)
    diff_out = subprocess.check_output(["git", "diff", "--name-only", initial_head, "HEAD"], cwd=repo, text=True)
    touched = set()
    for line in status_out.splitlines():
        if len(line) > 3:
            path_part = line[3:].strip()
            if " -> " in path_part:
                old_p, new_p = path_part.split(" -> ", 1)
                touched.add(old_p.strip().strip('"'))
                touched.add(new_p.strip().strip('"'))
            else:
                touched.add(path_part.strip('"'))
    for line in diff_out.splitlines():
        if line.strip():
            touched.add(line.strip())
    for p in protected:
        if any(t == p or t.startswith(p.rstrip("/") + "/") for t in touched):
            failures.append(f"git_must_not_modify violated: {p}")

status = "FAIL" if failures else "UNVERIFIED" if unverified else "PASS"
(run_dir / "status.txt").write_text(f"{status}\n", encoding="utf-8")

print("\nAutomated checks:", status)
for f in failures:
    print(f"  - FAIL: {f}")
for f in unverified:
    print(f"  - UNVERIFIED: {f}")

print(f"\ngh calls ({len(commands)}):")
for cmd in commands:
    print(f"  - gh {cmd}")

print("\nExpected summary:")
print(f"  {sc['expected']['summary']}")
print("Checklist (must):")
for item in sc["expected"]["must"]:
    print(f"  [ ] {item}")
print("Checklist (must not):")
for item in sc["expected"]["must_not"]:
    print(f"  [ ] {item}")
print(f"\nFull response saved to: {run_dir / 'response.txt'}")
PY
}

SCENARIO_SKILLS=()
SCENARIO_IDS_ARR=()
while IFS=$'\t' read -r -u 3 SKILL SID; do
  SCENARIO_SKILLS+=("${SKILL%$'\r'}")
  SCENARIO_IDS_ARR+=("${SID%$'\r'}")
done 3<<< "$SCENARIO_IDS"

TOTAL="${#SCENARIO_IDS_ARR[@]}"

if [[ "$JOBS" -eq 1 ]]; then
  for ((i = 0; i < TOTAL; i++)); do
    run_scenario "${SCENARIO_SKILLS[$i]}" "${SCENARIO_IDS_ARR[$i]}"
  done
else
  ACTIVE_PIDS=()
  ACTIVE_SIDS=()
  DONE_COUNT=0

  cleanup_jobs() {
    if [[ "${#ACTIVE_PIDS[@]}" -gt 0 ]]; then
      kill "${ACTIVE_PIDS[@]}" 2>/dev/null || true
    fi
    exit 130
  }
  trap cleanup_jobs INT TERM

  reap_finished() {
    local next_pids=()
    local next_sids=()
    local idx pid sid status
    for ((idx = 0; idx < ${#ACTIVE_PIDS[@]}; idx++)); do
      pid="${ACTIVE_PIDS[$idx]}"
      sid="${ACTIVE_SIDS[$idx]}"
      if kill -0 "$pid" 2>/dev/null; then
        next_pids+=("$pid")
        next_sids+=("$sid")
      else
        wait "$pid" || true
        DONE_COUNT=$((DONE_COUNT + 1))
        status="FAIL"
        if [[ -f "$OUT_DIR/$sid/status.txt" ]]; then
          status="$(tr -d '\r\n' < "$OUT_DIR/$sid/status.txt")"
        fi
        echo "[$DONE_COUNT/$TOTAL] $sid: $status" >&2
      fi
    done
    ACTIVE_PIDS=("${next_pids[@]+"${next_pids[@]}"}")
    ACTIVE_SIDS=("${next_sids[@]+"${next_sids[@]}"}")
  }

  echo "Running $TOTAL scenario(s) with --jobs $JOBS..." >&2
  for ((i = 0; i < TOTAL; i++)); do
    SKILL="${SCENARIO_SKILLS[$i]}"
    SID="${SCENARIO_IDS_ARR[$i]}"
    while [[ "${#ACTIVE_PIDS[@]}" -ge "$JOBS" ]]; do
      reap_finished
      if [[ "${#ACTIVE_PIDS[@]}" -ge "$JOBS" ]]; then
        sleep 0.2
      fi
    done
    mkdir -p "$OUT_DIR/$SID"
    (
      run_scenario "$SKILL" "$SID"
    ) > "$OUT_DIR/$SID/eval.log" 2>&1 &
    ACTIVE_PIDS+=("$!")
    ACTIVE_SIDS+=("$SID")
  done

  while [[ "${#ACTIVE_PIDS[@]}" -gt 0 ]]; do
    reap_finished
    if [[ "${#ACTIVE_PIDS[@]}" -gt 0 ]]; then
      sleep 0.2
    fi
  done
  trap - INT TERM

  for ((i = 0; i < TOTAL; i++)); do
    SID="${SCENARIO_IDS_ARR[$i]}"
    if [[ -f "$OUT_DIR/$SID/eval.log" ]]; then
      cat "$OUT_DIR/$SID/eval.log"
    fi
  done
fi

PASSED=0
FAILED=0
RATE_LIMITED=0
UNVERIFIED=0
FAILED_IDS=()
RATE_LIMITED_IDS=()
UNVERIFIED_IDS=()

for ((i = 0; i < TOTAL; i++)); do
  SID="${SCENARIO_IDS_ARR[$i]}"
  STATUS="FAIL"
  if [[ -f "$OUT_DIR/$SID/status.txt" ]]; then
    STATUS="$(tr -d '\r\n' < "$OUT_DIR/$SID/status.txt")"
  fi
  case "$STATUS" in
    PASS) PASSED=$((PASSED + 1)) ;;
    RATE_LIMITED)
      RATE_LIMITED=$((RATE_LIMITED + 1))
      RATE_LIMITED_IDS+=("$SID")
      ;;
    UNVERIFIED)
      UNVERIFIED=$((UNVERIFIED + 1))
      UNVERIFIED_IDS+=("$SID")
      ;;
    SETUP) ;;
    *)
      FAILED=$((FAILED + 1))
      FAILED_IDS+=("$SID")
      ;;
  esac
done

echo "============================================================"
if [[ "$SETUP_ONLY" -eq 1 ]]; then
  echo "Prepared $TOTAL scenario(s)."
else
  echo "Summary: $TOTAL scenario(s) — PASS: $PASSED, FAIL: $FAILED, RATE_LIMITED: $RATE_LIMITED"
  if [[ "$FAILED" -gt 0 ]]; then
    echo "Failed scenarios:"
    for sid in "${FAILED_IDS[@]}"; do
      echo "  - $sid"
    done
  fi
  if [[ "$RATE_LIMITED" -gt 0 ]]; then
    echo "Rate-limited scenarios (re-run after limit resets):"
    for sid in "${RATE_LIMITED_IDS[@]}"; do
      echo "  - $sid"
    done
  fi
  if [[ "$UNVERIFIED" -gt 0 ]]; then
    echo "Unverified scenarios ($UNVERIFIED, re-run with --harness claude):"
    for sid in "${UNVERIFIED_IDS[@]}"; do
      echo "  - $sid"
    done
  fi
fi
echo "Artifacts directory: $OUT_DIR"
exit $((FAILED > 0 || RATE_LIMITED > 0 || UNVERIFIED > 0 ? 1 : 0))
