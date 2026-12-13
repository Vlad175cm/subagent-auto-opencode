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
- Decision: deny `edit`, `shell`, `question`, and `subagent` for `reviewer`; the coordinator passes the diff, untracked file paths, and test output.
- Alternatives: allow only `git diff` / `git status` — shell commands cannot be guaranteed to be read-only; allow full shell — breaks the read-only contract.
- Consequences: the review package must be complete; if context is missing, the reviewer reports `Not checked` instead of guessing.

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
- Decision: append `AGENTS.snippet.md` between `<!-- subagent-auto-opencode:begin -->` and `<!-- subagent-auto-opencode:end -->`; skip when the markers or the skill ID are already present; back up every changed file as `<file>.bak.<timestamp>`.
- Alternatives: overwrite `AGENTS.md` — unacceptable; print the snippet only — the rule would be missing after install; separate file only — the model would not load it automatically.
- Consequences: repeated installs are idempotent; users still need to review `AGENTS.md` if they have custom rules.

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
