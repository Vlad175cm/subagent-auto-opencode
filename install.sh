#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}"
DRY_RUN=0

BEGIN_MARK="<!-- subagent-auto-opencode:begin -->"
END_MARK="<!-- subagent-auto-opencode:end -->"
SKILL_ID="subagent-orchestration"

usage() {
  cat <<'EOF'
Install the subagent-orchestration skill and its three subagents.

Usage:
  ./install.sh [--dry-run] [--help]

Options:
  --dry-run   Print what would happen without writing anything.
  --help      Show this help.

Environment:
  OPENCODE_CONFIG_DIR   Target OpenCode config directory.
                        Default: ~/.config/opencode

The installer copies:
  agents/reviewer.md, agents/debugger.md, agents/implementer.md
  skills/subagent-orchestration/SKILL.md
and appends the rule from AGENTS.snippet.md to AGENTS.md.

Existing files are backed up as <file>.bak.<timestamp>.
The AGENTS.md block is skipped when the skill is already mentioned there.
EOF
}

say() {
  printf '%s\n' "$*"
}

run() {
  if [ "$DRY_RUN" -eq 1 ]; then
    say "DRY: $*"
  else
    "$@"
  fi
}

backup_path() {
  local target="$1"
  [ -e "$target" ] || return 0

  local base="${target}.bak.$(date +%Y%m%d-%H%M%S)"
  local backup="$base"
  local n=1

  while [ -e "$backup" ]; do
    backup="${base}-${n}"
    n=$((n + 1))
  done

  say "Backup: $target -> $backup"
  run cp -a -- "$target" "$backup"
}

install_file() {
  local src="$1"
  local dest="$2"

  if [ -f "$dest" ] && cmp -s -- "$src" "$dest"; then
    say "Up to date: $dest"
    return 0
  fi

  backup_path "$dest"
  say "Install: $dest"
  run mkdir -p -- "$(dirname -- "$dest")"
  run cp -- "$src" "$dest"
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      say "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

say "OpenCode config: $CONFIG_DIR"

for agent in reviewer debugger implementer; do
  install_file "$SCRIPT_DIR/agents/${agent}.md" "$CONFIG_DIR/agents/${agent}.md"
done

install_file \
  "$SCRIPT_DIR/skills/${SKILL_ID}/SKILL.md" \
  "$CONFIG_DIR/skills/${SKILL_ID}/SKILL.md"

AGENTS_FILE="$CONFIG_DIR/AGENTS.md"
SNIPPET_FILE="$SCRIPT_DIR/AGENTS.snippet.md"

if [ -f "$AGENTS_FILE" ] && { grep -qF -- "$BEGIN_MARK" "$AGENTS_FILE" || grep -q -- "$SKILL_ID" "$AGENTS_FILE"; }; then
  say "Rule already present in $AGENTS_FILE; skipping."
else
  backup_path "$AGENTS_FILE"
  say "Append rule: $AGENTS_FILE"
  if [ "$DRY_RUN" -eq 1 ]; then
    say "DRY: append $SNIPPET_FILE to $AGENTS_FILE"
  else
    mkdir -p -- "$CONFIG_DIR"
    if [ -f "$AGENTS_FILE" ] && [ -s "$AGENTS_FILE" ]; then
      printf '\n' >> "$AGENTS_FILE"
    fi
    cat "$SNIPPET_FILE" >> "$AGENTS_FILE"
  fi
fi

say "Done. Run: opencode reload"
