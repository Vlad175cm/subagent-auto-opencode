---
name: subagent-orchestration
description: Use when a task changes code, fixes a bug, or needs implementation, review, or debugging — routes non-trivial code work through implementer, reviewer, and debugger subagents. Triggers include feature, bugfix, failing test, AssertionError, refactor, code change, code review, debugging, "напиши код", "почини", "разберись", "сделай ревью", "отлади", "проверь изменения".
---

# Subagent Orchestration

The main session coordinates. `implementer` writes and fixes code, `reviewer` checks it read-only, `debugger` finds root causes. Every non-trivial code change ends with a reviewer verdict.

**Core principle:** fresh context per role + a crafted brief + an independent blocking review. The coordinator keeps its context for routing, decisions, and talking to the user.

## Scope

Use this skill when a task:

- changes source code, tests, scripts, or build configuration;
- fixes a bug, a failing test, or a reproducible error;
- asks for a code review or a debugging pass;
- needs implementation to answer a question.

A bug fix is never trivial, even when the patch is one line. A failing test or a reproducible error starts with `debugger`.

Do not use it for:

- docs, README, comments, or formatting-only changes;
- a typo or a rename with no behavior change;
- answering a question by reading existing code (use `explore`).

When unsure, treat the change as non-trivial and delegate. One extra review costs less than a regression. "Trivial" means the behavior does not change; a one-line fix that changes behavior is not trivial. The user may explicitly ask you to work inline; that overrides the pipeline, and you should say so when reporting.

If the request is vague or large and `task-understanding` is available, use it first. This skill starts once there is a task to implement.

## Routing

| Situation | Subagents |
|---|---|
| Non-trivial code change | `implementer` → `reviewer` |
| Reviewer returned Critical or Important | `implementer` (fix) → `reviewer` (re-review) |
| Bug, failing test, unclear behavior | `debugger` → `implementer` → `reviewer` |
| Question about existing code | `explore` |
| Two or more independent tasks | parallel `implementer` calls → one `reviewer` per change |

Never run `reviewer` before `implementer` finished the change. Never let `implementer` review its own diff.

## The loop

1. **Classify.** Decide whether the change is trivial. If it is a bug or a failing test, start with `debugger`; otherwise start with `implementer`.
2. **Brief the implementer.** Give it the task, absolute workspace path, files in scope, requirements and acceptance criteria, constraints, test commands, and the no-commit rules. Paste the plan or spec section verbatim when one exists.
3. **Collect the review package.** Run `git status --short`, `git diff HEAD`, `git diff --stat`, and list untracked files. `git diff HEAD` includes staged and unstaged changes; untracked files are not in the diff, so pass their paths and let the reviewer read them.
4. **Brief the reviewer.** Include the requirement, the diff, untracked file paths, and the test commands with their output. The reviewer has no shell, so everything it needs must be in the brief.
5. **Act on findings.** Critical and Important block. Dispatch `implementer` with those findings verbatim, then dispatch `reviewer` again with the new diff and the previous findings list. Cap the fix loop at three rounds; after that, stop and ask the user. Minor findings are recorded and deferred, not used to expand scope.
6. **Report.** State what changed, the reviewer verdict, tests run, deferred minors, and any explicit override the user requested.

A task is done only when the reviewer's latest verdict is `APPROVE` with no Critical or Important findings.

## Brief templates

### Implementer

```text
Task: <one sentence>
Workspace: <absolute path>
Requirements: <paste the task or spec section>
Files in scope: <paths, or "discover and stay within X">
Constraints: <patterns, APIs, do-not-touch areas>
Acceptance: <observable criteria>
Tests: <commands and expected result>
Rules: do not commit, push, or stage; leave changes in the working tree; report changed files, tests, and blockers.
```

### Reviewer

```text
Review the change in <absolute workspace path>.
Requirement: <paste the task or spec section>
Changed files: <list>
Diff:
<git diff HEAD output>
Untracked files: <paths; read them>
Tests: <command and output>
Return VERDICT and findings by severity with file:line. Do not edit files.
```

### Debugger

```text
Bug: <symptom>
Expected: <what should happen>
Actual: <what happens>
Reproduce: <command or steps>
Recent changes: <diff or summary>
Logs: <paste relevant output>
Scope: <files or area>
Return root cause, evidence, proposed fix, and regression test. Do not edit files.
```

## Parallelism

Subagents run in background and report when idle. Dispatch independent implementers together, then review each change separately.

Parallel work is safe only when tasks touch disjoint files or run in separate worktrees. If two tasks touch the same file, or one depends on the other, run them sequentially. Never parallelize one change's fix and its review.

## Context hygiene

- Subagents start fresh and cannot see this session. Never paste the full conversation.
- Pass the task, requirement, diff, paths, and commands. Link to a plan or spec file when it is long.
- Use absolute paths.
- Keep briefs short enough that the role's output stays the focus.

## References

Load the referenced skill when its situation matches. Do not copy its text here.

- `requesting-code-review` — review package details and the reviewer template.
- `subagent-driven-development` — executing a plan task-by-task with per-task review.
- `systematic-debugging` — root-cause discipline before proposing a fix.
- `dispatching-parallel-agents` — parallel dispatch patterns.

## Quick reference

| Agent | Edit | Shell | Commit | Output |
|---|---|---|---|---|
| `implementer` | yes | yes, except commit/push/add/stage/reset/stash | no | changed files, tests, blockers |
| `reviewer` | no | no | no | verdict and findings |
| `debugger` | no | yes, except commit/push and destructive Git/file commands | no | root cause and fix plan |

## Common rationalizations

| Excuse | Reality |
|---|---|
| "This change is small, I'll skip the reviewer" | The size of the diff is not the size of the risk. Small changes cause outages. |
| "I'll review my own diff, it's faster" | Same author, same blind spots. The reviewer exists to have different ones. |
| "Debugging is faster if I just fix it" | A fix without a root cause hides the next failure. Use `debugger` first. |
| "The subagent needs my whole session history" | It needs the task, requirement, diff, and commands. History adds noise and burns context. |
| "I'll dispatch implementer and reviewer together to save time" | The reviewer would review an unfinished change. Serialize. |
| "Critical can be fixed later" | Then the task is not done. Only Minor may be deferred. |
| "I'll commit so the diff is clean" | `implementer` must not commit. `git diff HEAD` already gives a review range. |
| "The reviewer is wrong, I'll ignore it" | Push back only with evidence: a test, code, or the spec. |
| "Parallel implementers are fine, they're independent" | Only with disjoint files or separate worktrees. Otherwise they overwrite each other. |

## Red flags

- You edited source code yourself instead of dispatching `implementer`.
- You declared the task done without a `VERDICT:` line from `reviewer`.
- You accepted Critical or Important as "later".
- `implementer` committed, pushed, or staged changes.
- `reviewer` edited a file or asked for shell access.
- `debugger` proposed a fix without evidence.
- Two implementers worked on overlapping files.
- You pasted the session transcript into a subagent brief.
