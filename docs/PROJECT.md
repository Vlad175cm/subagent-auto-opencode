# subagent-auto-opencode

> Living project document. Updated by the agent in every task.

## Goals

- Package the `subagent-orchestration` skill and three OpenCode subagents as a standalone, installable project.
- Make non-trivial code changes go through a writer, a read-only reviewer, and a root-cause debugger.
- Keep the installation reversible: backups, no network, no `sudo`, no runtime dependencies.

## Current state

- v0.1.0 is packaged locally; GitHub publication is the remaining step of T-001.
- The repository contains the skill, three agents, an installer, a self-check script, bilingual READMEs, and these docs.
- The installer was tested in isolated `OPENCODE_CONFIG_DIR` directories: first install, repeated install, backup on conflict, stale block replacement, malformed marker refusal, `--dry-run`, `--help`, unknown option, symlinked file/agents-directory/config-directory refusal, and relative/root path rejection.
- The source skill and agents are the same files used in the author's global OpenCode config.
- No GitHub Actions. `scripts/check.sh` validates the repository structure and permissions and runs installer integration tests in a temporary config; automated model E2E is tracked as T-002.

## Architecture

- `skills/subagent-orchestration/SKILL.md` — routing, review loop, brief templates, rationalizations.
- `agents/reviewer.md` — read-only reviewer; denies edit, shell, question, and subagent permissions.
- `agents/debugger.md` — read-only through edit tools; shell allowed for reproduction, with commit/push and destructive Git/file commands denied.
- `agents/implementer.md` — full edit access and shell; commit, push, staging, and subagents denied.
- `install.sh` — copies the files into `OPENCODE_CONFIG_DIR` (default `${XDG_CONFIG_HOME:-$HOME/.config}/opencode`), creates timestamped backups, appends or replaces the rule from `AGENTS.snippet.md` between markers, and refuses symlinked destinations and parent directories.
- `AGENTS.snippet.md` — the global delegation rule, including the "bug fix is never trivial" clause.
- `scripts/check.sh` — repository self-check without a running OpenCode server.
- `README.md` / `README.ru.md` — English and Russian user documentation.

## Run

```bash
# install
./install.sh
opencode reload

# repository self-check
bash scripts/check.sh

# dry run into an isolated config
OPENCODE_CONFIG_DIR=/tmp/opencode/check ./install.sh --dry-run
```

## External dependencies

- OpenCode V2.
- Bash and `git` for installation.
- Optional skills referenced by the skill: `task-understanding`, `requesting-code-review`, `subagent-driven-development`, `systematic-debugging`, `dispatching-parallel-agents`.
- No package manager, database, service, or network access.

## Known problems and risks

- The rule is an instruction to a model, not a hard hook; the model can ignore it. Expected routing was smoke-tested manually; automated E2E is T-002.
- `implementer` has full file and shell access. The pipeline reduces risk but does not sandbox the agent.
- The reviewer has no shell, so the coordinator must provide the diff, untracked file list, and test output.
- Parallel implementers are safe only on disjoint files or separate worktrees; the skill documents this constraint.
- No CI yet; `scripts/check.sh` is run manually and includes installer integration tests.
- OpenCode V1 is not supported or tested.
