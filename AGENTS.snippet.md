<!-- subagent-auto-opencode:begin -->
## Delegating code to subagents

For any non-trivial code change (feature, bug fix, refactor, script, tests, build config),
load the `subagent-orchestration` skill and follow it: `implementer` writes the code,
`reviewer` checks it with a blocking review, `debugger` diagnoses failures.

A bug fix is never trivial: a failing test or a reproducible error always goes through
`debugger` → `implementer` → `reviewer`, even when the patch is one line.

Trivial — a typo, a rename with no behavior change, formatting, docs/comments — may be
edited directly. "Trivial" means the behavior does not change.
<!-- subagent-auto-opencode:end -->
