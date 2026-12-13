#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
FAILED=0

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
  scripts/check.sh; do
  require_file "$file"
done

for agent in reviewer debugger implementer; do
  require_line "agents/${agent}.md" '^mode: subagent$' "agents/${agent}.md has mode: subagent"
done

require_line "skills/subagent-orchestration/SKILL.md" '^name: subagent-orchestration$' "skill name is subagent-orchestration"
require_line "AGENTS.snippet.md" '^<!-- subagent-auto-opencode:begin -->$' "AGENTS.snippet.md has begin marker"
require_line "AGENTS.snippet.md" '^<!-- subagent-auto-opencode:end -->$' "AGENTS.snippet.md has end marker"
require_line "LICENSE" '^Copyright \(c\) 2026 Vladislav \(Vlad175cm\)$' "LICENSE copyright line"
require_line "README.md" 'README\.ru\.md' "README.md links to README.ru.md"
require_line "README.ru.md" 'README\.md' "README.ru.md links to README.md"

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

if [ "$FAILED" -ne 0 ]; then
  printf '\nRepository check failed.\n' >&2
  exit 1
fi

printf '\nRepository check passed.\n'
