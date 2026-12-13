# CHANGELOG

## 2026-12

### 2026-12-13 — T-001 — v0.1.0 initial release

What: packaged the `subagent-orchestration` skill, `reviewer`, `debugger`, and `implementer` agents, an idempotent installer, a repository self-check, bilingual READMEs, and living docs.
Why: make the writer/reviewer/debugger split installable in any OpenCode V2 setup and keep review blocking instead of optional.
Files: `install.sh`, `AGENTS.snippet.md`, `agents/*.md`, `skills/subagent-orchestration/SKILL.md`, `scripts/check.sh`, `README.md`, `README.ru.md`, `LICENSE`, `docs/*`.
Verify: `bash scripts/check.sh` → passed; installs into an isolated `OPENCODE_CONFIG_DIR` → one AGENTS block, no duplicate on the second run; stale block replaced; malformed markers refused; backup on conflict; dry run does not modify the config; unknown option exits 2; relative and root paths fail; symlinked AGENTS.md, agents directory, and config directory refused; `bash -n install.sh` → OK; `gh repo view` → PUBLIC, default branch main; clean clone install → passed.
