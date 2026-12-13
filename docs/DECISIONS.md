# Decisions

### D-001: One orchestration skill plus three separate subagents

- Date: 2026-12-13
- Status: accepted
- Context: OpenCode's built-in `general` and `explore` agents do not provide role-specific permissions or system prompts for writing, reviewing, and debugging.
- Decision: ship one `subagent-orchestration` skill and three custom subagents: `reviewer`, `debugger`, `implementer`.
- Alternatives: a skill-only package on built-in agents — no enforceable read-only reviewer; three separate skills — overlapping triggers and duplicated instructions.
- Consequences: roles have their own permissions and prompts; the skill stays thin and references optional superpowers workflows.

### D-002: The reviewer has no shell access

- Date: 2026-12-13
- Status: accepted
- Context: read-only review must be enforced by permissions, not only by a prompt.
- Decision: deny `edit`, `shell`, `question`, `subagent`, `read *.env`, `read *.env.*`, `grep`, `glob`, `external_directory`, `execute`, `webfetch`, and `websearch` for `reviewer`; the coordinator passes the diff, untracked file paths, and test output.
- Alternatives: allow only `git diff` / `git status` — shell commands cannot be guaranteed to be read-only; allow full shell — breaks the read-only contract; keep grep/glob — they can surface `.env` contents and bypass the read deny.
- Consequences: the review package must be complete; if context is missing, the reviewer reports `Not checked` instead of guessing, and it cannot read `.env`, search the tree, access external directories, or fetch web content.

### D-003: Keep the skill ID `subagent-orchestration`

- Date: 2026-12-13
- Status: accepted
- Context: the repository is named `subagent-auto-opencode`, but the skill is already installed and referenced by that ID in the author's global config.
- Decision: keep the skill ID and install path `skills/subagent-orchestration/`; the repository name is independent.
- Alternatives: rename the skill to `subagent-auto-opencode` — matches the repo name but breaks existing installs and requires changes in `AGENTS.md`, the installer, and the README.
- Consequences: the repo name and skill ID differ; the README states the mapping explicitly.

### D-004: The installer appends a marked block and creates backups

- Date: 2026-12-13
- Status: accepted
- Context: the delegation rule must reach the global `AGENTS.md`, but the installer must not destroy or duplicate user rules.
- Decision: append or replace the marked block; skip only when the block is byte-identical; reject malformed markers; refuse symlinked destinations; back up every changed file as `<file>.bak.<timestamp>`.
- Alternatives: skip whenever the skill ID appears — stale rules would never update; follow symlinks — the backup becomes a symlink to the modified target and the original content is lost; print the snippet only — the rule would be missing after install.
- Consequences: repeated installs are idempotent, stale rules update, and stow/chezmoi users need the manual install; users still review `AGENTS.md` if they have custom rules.

### D-005: Public repository, MIT license, tag v0.1.0

- Date: 2026-12-13
- Status: accepted
- Context: the project is a small, reusable developer tool with no secrets or proprietary logic.
- Decision: publish under `Vlad175cm/subagent-auto-opencode` as a public MIT repository with a `v0.1.0` tag and no GitHub Release.
- Alternatives: private repository — limits sharing and testing; Apache-2.0 — heavier for a small documentation-heavy project; no tag — no fixed first version.
- Consequences: the code can be forked and reused; the author keeps the copyright notice; future versions need their own tags.

### D-006: Documentation is in English despite the autodocs default

- Date: 2026-12-13
- Status: accepted
- Context: the public repository targets an international OpenCode audience; the author's preferred language is Russian.
- Decision: write `docs/*` in English and provide `README.ru.md` for Russian readers.
- Alternatives: Russian docs — harder for international contributors; two full doc sets — unnecessary for a small project.
- Consequences: docs and code terms are consistent in English; Russian readers get the mirrored README.

### D-007: No allow-all permission rule in custom agents

- Date: 2026-12-13
- Status: accepted
- Context: OpenCode V2 merges agent rules after the global policy and the last match wins; an `allow *` rule removed the global `.env` ask and any user deny rules.
- Decision: remove `allow *` from all three agents; rely on the base policy and keep only explicit denies.
- Alternatives: keep `allow *` for predictable tool access — weakens every user restriction; copy global rules into each agent — duplicates and drifts.
- Consequences: agents inherit global restrictions; role boundaries are explicit denies; users can tighten permissions without editing the agents.

### D-008: Debugger shell is not a sandbox

- Date: 2026-12-13
- Status: accepted
- Context: the debugger needs shell to reproduce failures, but shell can modify files; the earlier "read-only" claim overstated what permissions enforce.
- Decision: keep shell for reproduction, deny commit/push/checkout/restore/clean/reset/stash/apply, `rm`, `mv`, `sed -i`, and `perl -pi`; document that shell is not a sandbox.
- Alternatives: remove shell entirely — no reproduction; allowlist test runners — project-specific and brittle; leave shell unrestricted — contradicts the diagnosis-only role.
- Consequences: the contract is honest; a determined command can still write through redirection or another tool, so the parent must review the workspace.

### D-009: Self-check runs installer integration tests

- Date: 2026-12-13
- Status: accepted
- Context: static frontmatter checks can pass while `install.sh` duplicates blocks, writes during dry-run, or loses backups.
- Decision: `scripts/check.sh` installs into a `mktemp` config twice and tests stale and malformed blocks, backups, dry-run, invalid option, symlink refusal, and relative-path rejection.
- Alternatives: only `bash -n` — misses behavior; a separate test script — more files and no single gate.
- Consequences: `check.sh` is slower but catches installer regressions; model-level E2E remains T-002.
