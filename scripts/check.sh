#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
FAILED=0
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/subagent-check.XXXXXX")"

cleanup() {
  rm -rf -- "$TMP_DIR"
}
trap cleanup EXIT

ok() {
  printf 'OK: %s\n' "$1"
}

bad() {
  printf 'FAIL: %s\n' "$1" >&2
  FAILED=1
}

require_file() {
  if [ -f "$ROOT/$1" ]; then
    ok "$1"
  else
    bad "missing $1"
  fi
}

require_exec() {
  if [ -x "$ROOT/$1" ]; then
    ok "$1 is executable"
  else
    bad "$1 is not executable"
  fi
}

require_line() {
  local file="$1"
  local pattern="$2"
  local label="$3"

  if grep -qE -- "$pattern" "$ROOT/$file"; then
    ok "$label"
  else
    bad "$label"
  fi
}

require_deny() {
  local file="$1"
  local action="$2"
  local resource="$3"
  local label="$4"

  if awk -v a="$action" -v r="$resource" '
    $1 == "-" && $2 == "action:" {
      act = $0
      sub(/^[[:space:]]*-[[:space:]]*action:[[:space:]]*/, "", act)
      gsub(/"/, "", act)
      res = ""
      inblock = 1
      next
    }
    inblock && $1 == "resource:" {
      res = $0
      sub(/^[[:space:]]*resource:[[:space:]]*/, "", res)
      gsub(/"/, "", res)
      next
    }
    inblock && $1 == "effect:" {
      if (act == a && res == r && $2 == "deny") {
        found = 1
      }
      inblock = 0
      next
    }
    END { exit(found ? 0 : 1) }
  ' "$ROOT/$file"; then
    ok "$label"
  else
    bad "$label"
  fi
}

require_no_allow() {
  local file="$1"
  local label="$2"

  if grep -q 'effect: allow' "$ROOT/$file"; then
    bad "$label"
  else
    ok "$label"
  fi
}

run_install() {
  OPENCODE_CONFIG_DIR="$1" "$ROOT/install.sh" >/dev/null 2>&1
}

for file in \
  README.md \
  README.ru.md \
  LICENSE \
  .gitignore \
  install.sh \
  AGENTS.snippet.md \
  agents/reviewer.md \
  agents/debugger.md \
  agents/implementer.md \
  skills/subagent-orchestration/SKILL.md \
  scripts/check.sh \
  docs/PROJECT.md \
  docs/TASKS.md \
  docs/CHANGELOG.md \
  docs/DECISIONS.md; do
  require_file "$file"
done

for agent in reviewer debugger implementer; do
  require_line "agents/${agent}.md" '^mode: subagent$' "agents/${agent}.md has mode: subagent"
  require_line "agents/${agent}.md" '^description: .+' "agents/${agent}.md has a description"
  require_no_allow "agents/${agent}.md" "agents/${agent}.md has no allow-all rule"
done

require_line "skills/subagent-orchestration/SKILL.md" '^name: subagent-orchestration$' "skill name is subagent-orchestration"
require_line "skills/subagent-orchestration/SKILL.md" '^description: .+' "skill has a description"

require_deny "agents/reviewer.md" "edit" "*" "reviewer denies edit"
require_deny "agents/reviewer.md" "shell" "*" "reviewer denies shell"
require_deny "agents/reviewer.md" "subagent" "*" "reviewer denies subagents"
require_deny "agents/reviewer.md" "read" "*.env" "reviewer denies .env reads"
require_deny "agents/reviewer.md" "read" "*.env.*" "reviewer denies .env.* reads"
require_deny "agents/reviewer.md" "webfetch" "*" "reviewer denies webfetch"
require_deny "agents/reviewer.md" "websearch" "*" "reviewer denies websearch"
require_deny "agents/reviewer.md" "external_directory" "*" "reviewer denies external directories"
require_deny "agents/reviewer.md" "execute" "*" "reviewer denies Code Mode execute"
require_deny "agents/reviewer.md" "grep" "*" "reviewer denies grep"
require_deny "agents/reviewer.md" "glob" "*" "reviewer denies glob"

require_deny "agents/debugger.md" "edit" "*" "debugger denies edit"
require_deny "agents/debugger.md" "subagent" "*" "debugger denies subagents"
require_deny "agents/debugger.md" "shell" "git commit*" "debugger denies git commit"
require_deny "agents/debugger.md" "shell" "git push*" "debugger denies git push"
require_deny "agents/debugger.md" "shell" "git checkout*" "debugger denies git checkout"
require_deny "agents/debugger.md" "shell" "git restore*" "debugger denies git restore"
require_deny "agents/debugger.md" "shell" "git reset*" "debugger denies git reset"
require_deny "agents/debugger.md" "shell" "git add*" "debugger denies git add"
require_deny "agents/debugger.md" "shell" "git stage*" "debugger denies git stage"
require_deny "agents/debugger.md" "shell" "rm *" "debugger denies rm"

require_deny "agents/implementer.md" "subagent" "*" "implementer denies subagents"
require_deny "agents/implementer.md" "shell" "git commit*" "implementer denies git commit"
require_deny "agents/implementer.md" "shell" "git push*" "implementer denies git push"
require_deny "agents/implementer.md" "shell" "git add*" "implementer denies git add"
require_deny "agents/implementer.md" "shell" "git stage*" "implementer denies git stage"
require_deny "agents/implementer.md" "shell" "git reset*" "implementer denies git reset"
require_deny "agents/implementer.md" "shell" "git rebase*" "implementer denies git rebase"

require_line "AGENTS.snippet.md" '^<!-- subagent-auto-opencode:begin -->$' "AGENTS.snippet.md has begin marker"
require_line "AGENTS.snippet.md" '^<!-- subagent-auto-opencode:end -->$' "AGENTS.snippet.md has end marker"
require_line "AGENTS.snippet.md" 'subagent-orchestration' "AGENTS.snippet.md names the skill"
require_line "AGENTS.snippet.md" 'bug fix is never trivial' "AGENTS.snippet.md keeps the bug-fix clause"

require_line "LICENSE" '^Copyright \(c\) 2026 Vladislav \(Vlad175cm\)$' "LICENSE copyright line"
require_line "README.md" 'README\.ru\.md' "README.md links to README.ru.md"
require_line "README.ru.md" 'README\.md' "README.ru.md links to README.md"
require_line "docs/CHANGELOG.md" 'v0\.1\.0' "CHANGELOG mentions v0.1.0"
require_line "docs/TASKS.md" 'T-001' "TASKS mentions T-001"
require_line "docs/DECISIONS.md" 'D-001' "DECISIONS mentions D-001"

require_exec install.sh
require_exec scripts/check.sh

if bash -n "$ROOT/install.sh"; then
  ok "install.sh syntax"
else
  bad "install.sh syntax"
fi

if bash -n "$ROOT/scripts/check.sh"; then
  ok "scripts/check.sh syntax"
else
  bad "scripts/check.sh syntax"
fi

if "$ROOT/install.sh" --help >/dev/null 2>&1; then
  ok "install.sh --help"
else
  bad "install.sh --help"
fi

if run_install "$TMP_DIR/config"; then
  ok "install into empty config"
else
  bad "install into empty config"
fi

if run_install "$TMP_DIR/config"; then
  ok "second install"
else
  bad "second install"
fi

if [ "$(grep -cF '<!-- subagent-auto-opencode:begin -->' "$TMP_DIR/config/AGENTS.md")" -eq 1 ]; then
  ok "AGENTS.md block is not duplicated"
else
  bad "AGENTS.md block is duplicated or missing"
fi

cp -a "$TMP_DIR/config" "$TMP_DIR/stale"
awk '/<!-- subagent-auto-opencode:begin -->/{print; print "STALE RULE"; next} {print}' \
  "$TMP_DIR/stale/AGENTS.md" > "$TMP_DIR/stale/AGENTS.md.tmp"
mv "$TMP_DIR/stale/AGENTS.md.tmp" "$TMP_DIR/stale/AGENTS.md"

if run_install "$TMP_DIR/stale"; then
  ok "stale AGENTS.md block can be updated"
else
  bad "stale AGENTS.md block update failed"
fi

if grep -q "STALE RULE" "$TMP_DIR/stale/AGENTS.md"; then
  bad "stale AGENTS.md block was not replaced"
else
  ok "stale AGENTS.md block was replaced"
fi

cp -a "$TMP_DIR/config" "$TMP_DIR/malformed"
grep -v '<!-- subagent-auto-opencode:end -->' "$TMP_DIR/malformed/AGENTS.md" \
  > "$TMP_DIR/malformed/AGENTS.md.tmp"
mv "$TMP_DIR/malformed/AGENTS.md.tmp" "$TMP_DIR/malformed/AGENTS.md"

if run_install "$TMP_DIR/malformed"; then
  bad "malformed AGENTS.md markers should fail"
else
  ok "malformed AGENTS.md markers fail"
fi

if [ "$(find "$TMP_DIR/config/agents" -name '*.md' | wc -l)" -eq 3 ]; then
  ok "three agents installed"
else
  bad "expected three installed agents"
fi

if [ -f "$TMP_DIR/config/skills/subagent-orchestration/SKILL.md" ]; then
  ok "skill installed"
else
  bad "skill not installed"
fi

mkdir -p "$TMP_DIR/backup/agents"
printf 'old reviewer\n' > "$TMP_DIR/backup/agents/reviewer.md"
printf '# old rules\n' > "$TMP_DIR/backup/AGENTS.md"

if run_install "$TMP_DIR/backup"; then
  ok "install over existing files"
else
  bad "install over existing files"
fi

if [ "$(find "$TMP_DIR/backup" -name '*.bak.*' | wc -l)" -ge 2 ]; then
  ok "backups created for conflicting files"
else
  bad "backups missing for conflicting files"
fi

BACKUP_FILE="$(find "$TMP_DIR/backup/agents" -name 'reviewer.md.bak.*' | head -1)"
if [ -n "$BACKUP_FILE" ] && [ "$(cat "$BACKUP_FILE")" = "old reviewer" ]; then
  ok "backup contains the previous file"
else
  bad "backup content is wrong"
fi

if OPENCODE_CONFIG_DIR="$TMP_DIR/dry" "$ROOT/install.sh" --dry-run >/dev/null 2>&1; then
  if [ -z "$(find "$TMP_DIR/dry" -type f 2>/dev/null || true)" ]; then
    ok "dry run writes nothing into an empty config"
  else
    bad "dry run wrote files into an empty config"
  fi
else
  bad "dry run into an empty config failed"
fi

BEFORE_SUM="$(cksum < "$TMP_DIR/config/AGENTS.md")"
BEFORE_TMP="$(ls -d "${TMPDIR:-/tmp}"/subagent-install.* 2>/dev/null | wc -l || true)"

if OPENCODE_CONFIG_DIR="$TMP_DIR/config" "$ROOT/install.sh" --dry-run >/dev/null 2>&1; then
  ok "dry run over an existing config"
else
  bad "dry run over an existing config failed"
fi

AFTER_SUM="$(cksum < "$TMP_DIR/config/AGENTS.md")"
AFTER_TMP="$(ls -d "${TMPDIR:-/tmp}"/subagent-install.* 2>/dev/null | wc -l || true)"

if [ "$BEFORE_SUM" = "$AFTER_SUM" ]; then
  ok "dry run does not modify AGENTS.md"
else
  bad "dry run modified AGENTS.md"
fi

if [ "$BEFORE_TMP" -eq "$AFTER_TMP" ]; then
  ok "dry run leaves no install temp directory"
else
  bad "dry run leaked an install temp directory"
fi

CODE=0
OPENCODE_CONFIG_DIR="$TMP_DIR/invalid" "$ROOT/install.sh" --bogus >/dev/null 2>&1 || CODE=$?
if [ "$CODE" -eq 2 ]; then
  ok "unknown option exits 2"
else
  bad "unknown option exit code is $CODE, expected 2"
fi

mkdir -p "$TMP_DIR/symlink"
printf 'real content\n' > "$TMP_DIR/symlink-target"
ln -s "$TMP_DIR/symlink-target" "$TMP_DIR/symlink/AGENTS.md"

if OPENCODE_CONFIG_DIR="$TMP_DIR/symlink" "$ROOT/install.sh" >/dev/null 2>&1; then
  bad "symlinked AGENTS.md should be refused"
else
  ok "symlinked AGENTS.md is refused"
fi

if [ "$(cat "$TMP_DIR/symlink-target")" = "real content" ]; then
  ok "symlink target was not modified"
else
  bad "symlink target was modified"
fi

mkdir -p "$TMP_DIR/real-agents" "$TMP_DIR/symlink-agents"
ln -s "$TMP_DIR/real-agents" "$TMP_DIR/symlink-agents/agents"

if OPENCODE_CONFIG_DIR="$TMP_DIR/symlink-agents" "$ROOT/install.sh" >/dev/null 2>&1; then
  bad "symlinked agents directory should be refused"
else
  ok "symlinked agents directory is refused"
fi

mkdir -p "$TMP_DIR/real-config" "$TMP_DIR/symlink-config-parent"
ln -s "$TMP_DIR/real-config" "$TMP_DIR/symlink-config-parent/config"

if OPENCODE_CONFIG_DIR="$TMP_DIR/symlink-config-parent/config" "$ROOT/install.sh" >/dev/null 2>&1; then
  bad "symlinked config directory should be refused"
else
  ok "symlinked config directory is refused"
fi

if OPENCODE_CONFIG_DIR="relative-path" "$ROOT/install.sh" >/dev/null 2>&1; then
  bad "relative OPENCODE_CONFIG_DIR should fail"
else
  ok "relative OPENCODE_CONFIG_DIR fails"
fi

if OPENCODE_CONFIG_DIR="/" "$ROOT/install.sh" >/dev/null 2>&1; then
  bad "root OPENCODE_CONFIG_DIR should fail"
else
  ok "root OPENCODE_CONFIG_DIR fails"
fi

if [ "$FAILED" -ne 0 ]; then
  printf '\nRepository check failed.\n' >&2
  exit 1
fi

printf '\nRepository check passed.\n'
