# subagent-auto-opencode

[English](README.md) | [Русский](README.ru.md)

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![OpenCode](https://img.shields.io/badge/OpenCode-V2-blue)

A skill and three subagents that make OpenCode delegate code work with a blocking review.

The main agent stops writing and reviewing its own diff. `implementer` writes and fixes code, `reviewer` checks it read-only, and `debugger` finds the root cause before anyone touches the code.

## Why I built this

I use OpenCode every day, and I kept hitting the same failure mode: the main agent writes a change, looks at its own diff, and declares victory. Small regressions slip through because the same context both authors and judges the work.

I built this skill and three subagents to separate those jobs. The coordinator keeps its context for routing and decisions; the writer, the reviewer, and the debugger each get a fresh context and a precise brief. The reviewer cannot edit files or run shell commands, so "read-only" is enforced by permissions, not by a polite request.

This repository is the setup I use myself. It is not a framework and it does not pin a model: the subagents inherit the model of the current session.

## What you get

| Component | Role | Edit | Shell | Commit |
|---|---|---|---|---|
| `subagent-orchestration` skill | Routes work and runs the review loop | — | — | — |
| `implementer` | Writes and fixes code, runs tests | yes | yes, except commit/push/add/stage/reset/stash | no |
| `reviewer` | Read-only review with blocking findings | no | no | no |
| `debugger` | Root-cause diagnosis; shell only for reproduction | no | yes, except commit/push, destructive Git, rm/mv/sed -i/perl -pi | no |

The skill also includes brief templates for each role, a three-round fix limit, and a list of rationalizations that normally make an agent skip review.

## How it works

Routing:

| Situation | Subagents |
|---|---|
| Non-trivial code change | `implementer` → `reviewer` |
| Reviewer returned Critical or Important | `implementer` (fix) → `reviewer` (re-review) |
| Bug, failing test, reproducible error | `debugger` → `implementer` → `reviewer` |
| Question about existing code | `explore` |
| Trivial typo, formatting, docs-only change | no subagents |

The loop:

1. The coordinator classifies the task and writes a brief.
2. `implementer` changes code, runs the named tests, and leaves everything uncommitted.
3. The coordinator collects `git status --short`, `git diff HEAD`, the untracked file list, and the test output into a review package.
4. `reviewer` returns `VERDICT: APPROVE` or `VERDICT: REQUEST CHANGES`, with findings by severity and `file:line`.
5. Critical and Important findings go back to `implementer` verbatim, then through `reviewer` again. After three rounds without a clean verdict, the coordinator stops and asks the user.
6. Minor findings are recorded and deferred.

A task is done only when the latest verdict is `APPROVE` with no Critical or Important findings.

## Install

Requirements:

- OpenCode V2.
- Bash and `git`.
- Optional: the superpowers skills referenced at the end of this README.

Quick start:

```bash
git clone https://github.com/Vlad175cm/subagent-auto-opencode.git
cd subagent-auto-opencode
./install.sh
opencode reload
```

By default the installer uses `${XDG_CONFIG_HOME:-$HOME/.config}/opencode`.

`install.sh`:

- copies the three agents into the config's `agents/`;
- copies the skill into the config's `skills/subagent-orchestration/`;
- appends or updates the delegation rule in `AGENTS.md` between markers;
- makes a `.bak.<timestamp>` copy of every file it changes;
- refuses symlinked destinations, so stow/chezmoi users should use the manual install;
- skips an unchanged block and replaces a stale one, so repeated runs do not duplicate it.

Options:

```bash
./install.sh --help
./install.sh --dry-run
OPENCODE_CONFIG_DIR=/path/to/opencode-config ./install.sh
```

Manual install, if you prefer to control every step:

```bash
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"

mkdir -p "$CONFIG_DIR/agents"
cp agents/*.md "$CONFIG_DIR/agents/"

mkdir -p "$CONFIG_DIR/skills/subagent-orchestration"
cp skills/subagent-orchestration/SKILL.md \
  "$CONFIG_DIR/skills/subagent-orchestration/"

if ! grep -q "subagent-orchestration" "$CONFIG_DIR/AGENTS.md" 2>/dev/null; then
  touch "$CONFIG_DIR/AGENTS.md"
  printf '\n' >> "$CONFIG_DIR/AGENTS.md"
  cat AGENTS.snippet.md >> "$CONFIG_DIR/AGENTS.md"
fi

opencode reload
```

The manual path does not create backups and `cp agents/*.md` overwrites existing files with the same names. Back up your existing agents and `AGENTS.md` first. Append the snippet only once, or use the marker-aware `install.sh` on a config you already manage.

## Usage

You do not need to invoke the skill manually. The global rule loads it for non-trivial code changes and bug fixes.

Feature:

```text
Add a farewell(name) function with a unittest test and run python3 -m unittest.
```

Expected: `implementer` writes the code and test, then `reviewer` returns a verdict. Nothing is committed.

Bug:

```text
The test is failing with AssertionError. Find the cause and fix it.
```

Expected: `debugger` produces the root cause and a regression plan, `implementer` applies the fix, `reviewer` checks the result.

Review only:

```text
Review the current diff. Do not edit anything.
```

Expected: `reviewer` returns `APPROVE` or `REQUEST CHANGES` with `file:line` findings.

If you want to force the pipeline, say so explicitly:

```text
Load the subagent-orchestration skill and work through it.
```

Trivial edits are intentionally left to the main agent: typos, formatting, comments, and renames that do not change behavior.

## Verify installation

```bash
opencode reload

# The three agents should be listed as subagents.
opencode debug agents

# The skill should be discoverable.
opencode api get /api/skill
```

If you have `jq`:

```bash
opencode debug agents \
  | jq -r '.[] | select(.id=="reviewer" or .id=="debugger" or .id=="implementer") | [.id,.mode] | @tsv'

opencode api get /api/skill \
  | jq -r '.data[] | select(.id=="subagent-orchestration") | .id'
```

Expected:

```text
debugger	subagent
implementer	subagent
reviewer	subagent
subagent-orchestration
```

Repository self-check:

```bash
bash scripts/check.sh
```

End-to-end smoke test. It needs `jq`, `python3`, and a configured Git identity:

```bash
WORK="$(mktemp -d)"
cd "$WORK"
git init -q
printf 'def greet(name):\n    return "Hello, " + name\n' > app.py
printf 'import unittest\nfrom app import greet\n\nclass T(unittest.TestCase):\n    def test_g(self):\n        self.assertEqual(greet("World"), "Hello, World")\n' > test_app.py
git add . && git commit -qm baseline

opencode run --auto --format json \
  "Add a farewell(name) function with a unittest test and run python3 -m unittest" > out.json

ROWS="$(jq -r 'select(.type=="tool_use") | [.part.tool, (.part.state.input.agent // "")] | @tsv' out.json \
  | awk -F '\t' '$1=="subagent" && ($2=="implementer" || $2=="reviewer")')"

test "$(printf '%s\n' "$ROWS" | grep -c .)" -eq 2
test "$(printf '%s\n' "$ROWS" | sed -n '1p')" = $'subagent\timplementer'
test "$(printf '%s\n' "$ROWS" | sed -n '2p')" = $'subagent\treviewer'
test "$(git log --oneline | wc -l)" -eq 1
```

Expected: `subagent implementer`, then `subagent reviewer`; `git log --oneline` still has one baseline commit.

## Safety

The subagents are not sandboxed. Read this before installing.

- `implementer` has full file and shell access. It is told not to commit, push, or stage, and the permissions deny `git commit*`, `git push*`, `git add*`, `git stage*`, and `git reset*`, but it can still change files in the workspace.
- `reviewer` has no edit and no shell permissions. It also denies `.env` reads, `grep`, `glob`, external directories, Code Mode `execute`, `webfetch`, and `websearch`. It receives the diff, the untracked file list, and the test output from the coordinator.
- `debugger` cannot edit through the edit tools and is told not to modify tracked files. It can run shell commands to reproduce a failure, but destructive Git commands, `rm`, `mv`, `sed -i`, and `perl -pi` are denied. Shell is not a sandbox: the permission list reduces risk, it does not prove read-only behavior.
- Never pass secrets, tokens, `.env` contents, or private keys to a subagent. The brief goes into a child session.
- Review the diff before you commit. The pipeline reduces risk; it does not remove the need for human judgment.
- The skill and rules are instructions to a model, not a hard hook. A model can still ignore them. `scripts/check.sh` validates the package and the installer; it does not run the model. The routing behavior was smoke-tested manually, and automated E2E is planned in T-002.

`install.sh` writes only inside `${XDG_CONFIG_HOME:-$HOME/.config}/opencode` (or `OPENCODE_CONFIG_DIR`), creates backups, refuses symlinked destinations, and does not use `sudo` or the network.

## Compatibility

- OpenCode V2 only. V1 configuration was not tested.
- No model is pinned. Subagents inherit the model of the parent session.
- Linux and macOS are supported. On Windows, WSL works only when OpenCode itself runs inside WSL; the installer writes to the WSL home, not to the Windows profile.
- The skill references optional skills; the core loop works without them:
  - `task-understanding`
  - `requesting-code-review`
  - `subagent-driven-development`
  - `systematic-debugging`
  - `dispatching-parallel-agents`

The references point to deeper workflows, not required dependencies. If `task-understanding` is missing, the skill falls back to normal classification.

## Rollback

The installer backs up every file it overwrites. If you had custom agents before installing, restore them from the oldest backups, which hold the pre-install state. If `AGENTS.md` did not exist before, remove the marked block instead of restoring a backup.

```bash
CONFIG_DIR="${OPENCODE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/opencode}"

# 1. Remove the installed files. Keep the skill directory if it has other files.
rm -f "$CONFIG_DIR/agents/reviewer.md"
rm -f "$CONFIG_DIR/agents/debugger.md"
rm -f "$CONFIG_DIR/agents/implementer.md"
rm -f "$CONFIG_DIR/skills/subagent-orchestration/SKILL.md"
rmdir "$CONFIG_DIR/skills/subagent-orchestration" 2>/dev/null || true

# 2. Restore the oldest backup: it is the pre-install state before any upgrades.
for f in agents/reviewer.md agents/debugger.md agents/implementer.md; do
  backup="$(ls -1tr "$CONFIG_DIR/$f".bak.* 2>/dev/null | head -1 || true)"
  [ -n "$backup" ] && cp "$backup" "$CONFIG_DIR/$f"
done

backup="$(ls -1tr "$CONFIG_DIR/skills/subagent-orchestration/SKILL.md".bak.* 2>/dev/null | head -1 || true)"
[ -n "$backup" ] && cp "$backup" "$CONFIG_DIR/skills/subagent-orchestration/SKILL.md"

# 3. Restore AGENTS.md from a backup, or remove the marked block if there is no backup.
backup="$(ls -1tr "$CONFIG_DIR/AGENTS.md".bak.* 2>/dev/null | head -1 || true)"
if [ -n "$backup" ]; then
  cp "$backup" "$CONFIG_DIR/AGENTS.md"
else
  perl -0pi -e 's/<!-- subagent-auto-opencode:begin -->.*?<!-- subagent-auto-opencode:end -->\n?//s' "$CONFIG_DIR/AGENTS.md"
  [ -s "$CONFIG_DIR/AGENTS.md" ] || rm -f "$CONFIG_DIR/AGENTS.md"
fi

opencode reload
```

`install.sh` refuses symlinked destinations and symlinked parent directories, so stow/chezmoi users should reverse the copy in their dotfiles repository instead.

## Repository layout

```text
subagent-auto-opencode/
├── README.md
├── README.ru.md
├── LICENSE
├── .gitignore
├── install.sh
├── AGENTS.snippet.md
├── agents/
│   ├── reviewer.md
│   ├── debugger.md
│   └── implementer.md
├── skills/
│   └── subagent-orchestration/
│       └── SKILL.md
├── scripts/
│   └── check.sh
└── docs/
    ├── PROJECT.md
    ├── TASKS.md
    ├── CHANGELOG.md
    └── DECISIONS.md
```

## License

MIT. See [LICENSE](LICENSE).

Author: [Vladislav (Vlad175cm)](https://github.com/Vlad175cm).
