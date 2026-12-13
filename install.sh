#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${OPENCODE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/opencode}"
DRY_RUN=0

BEGIN_MARK="<!-- subagent-auto-opencode:begin -->"
END_MARK="<!-- subagent-auto-opencode:end -->"
SKILL_ID="subagent-orchestration"
WORK_TMP="$(mktemp -d "${TMPDIR:-/tmp}/subagent-install.XXXXXX")"

cleanup() {
  rm -rf -- "$WORK_TMP"
}
trap cleanup EXIT

usage() {
  cat <<'EOF'
Install the subagent-orchestration skill and its three subagents.

Usage:
  ./install.sh [--dry-run] [--help]

Options:
  --dry-run   Print what would happen without writing config files.
  --help      Show this help.

Environment:
  OPENCODE_CONFIG_DIR   Target OpenCode config directory, absolute path.
                        Default: ${XDG_CONFIG_HOME:-$HOME/.config}/opencode

The installer copies:
  agents/reviewer.md, agents/debugger.md, agents/implementer.md
  skills/subagent-orchestration/SKILL.md
and updates the marked rule block in AGENTS.md.

Existing files are backed up as <file>.bak.<timestamp>.
Symlinked destinations and symlinked parent directories are refused.
EOF
}

say() {
  printf '%s\n' "$*"
}

fail() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

run() {
  if [ "$DRY_RUN" -eq 1 ]; then
    say "DRY: $*"
  else
    "$@"
  fi
}

refuse_symlink() {
  local path="$1"
  if [ -L "$path" ]; then
    fail "$path is a symlink; resolve it or use the manual install"
  fi
}

refuse_symlink_under_config() {
  local path="$1"
  local current="$path"

  while :; do
    refuse_symlink "$current"
    [ "$current" = "$CONFIG_DIR" ] && break
    [ "$current" = "/" ] && break
    current="$(dirname -- "$current")"
  done
}

validate_config_dir() {
  case "$CONFIG_DIR" in
    /|//|/..|/.)
      fail "refusing to use $CONFIG_DIR as OPENCODE_CONFIG_DIR"
      ;;
    *"/../"*|*"/..")
      fail "OPENCODE_CONFIG_DIR must not contain '..': $CONFIG_DIR"
      ;;
    /*)
      ;;
    *)
      fail "OPENCODE_CONFIG_DIR must be an absolute path: $CONFIG_DIR"
      ;;
  esac
}

validate_sources() {
  local file
  for file in \
    "$SNIPPET_FILE" \
    "$SCRIPT_DIR/agents/reviewer.md" \
    "$SCRIPT_DIR/agents/debugger.md" \
    "$SCRIPT_DIR/agents/implementer.md" \
    "$SCRIPT_DIR/skills/${SKILL_ID}/SKILL.md"; do
    [ -r "$file" ] || fail "missing or unreadable source file: $file"
  done
}

backup_path() {
  local target="$1"
  [ -e "$target" ] || return 0

  refuse_symlink_under_config "$target"

  local base="${target}.bak.$(date +%Y%m%d-%H%M%S)"
  local backup="$base"
  local n=1

  while [ -e "$backup" ]; do
    backup="${base}-${n}"
    n=$((n + 1))
  done

  if [ "$DRY_RUN" -eq 1 ]; then
    say "DRY: backup $target -> $backup"
  else
    say "Backup: $target -> $backup"
    cp -a -- "$target" "$backup"
  fi
}

install_file() {
  local src="$1"
  local dest="$2"

  refuse_symlink_under_config "$dest"

  if [ -f "$dest" ] && cmp -s -- "$src" "$dest"; then
    say "Up to date: $dest"
    return 0
  fi

  backup_path "$dest"
  say "Install: $dest"
  run mkdir -p -- "$(dirname -- "$dest")"
  run cp -- "$src" "$dest"
}

block_state() {
  local file="$1"

  [ -f "$file" ] || { printf 'absent\n'; return 0; }

  local any_begin any_end begin_line end_line
  any_begin="$(grep -cF -- "$BEGIN_MARK" "$file" || true)"
  any_end="$(grep -cF -- "$END_MARK" "$file" || true)"

  if [ "$any_begin" -eq 0 ] && [ "$any_end" -eq 0 ]; then
    if grep -q -- "$SKILL_ID" "$file"; then
      printf 'unmarked\n'
    else
      printf 'none\n'
    fi
    return 0
  fi

  begin_line="$(grep -nxF -- "$BEGIN_MARK" "$file" | head -1 | cut -d: -f1 || true)"
  end_line="$(grep -nxF -- "$END_MARK" "$file" | head -1 | cut -d: -f1 || true)"

  if [ -z "$begin_line" ] || [ -z "$end_line" ] || [ "$end_line" -le "$begin_line" ]; then
    printf 'malformed\n'
    return 0
  fi

  local block
  block="$(mktemp "$WORK_TMP/block.XXXXXX")"
  awk -v begin="$BEGIN_MARK" -v end="$END_MARK" '
    $0 == begin { inblock = 1 }
    inblock { print }
    $0 == end { exit }
  ' "$file" > "$block"

  if cmp -s -- "$block" "$SNIPPET_FILE"; then
    printf 'current\n'
  else
    printf 'stale\n'
  fi
}

replace_block() {
  local file="$1"
  local tmp
  tmp="$(mktemp "$WORK_TMP/rule.XXXXXX")"

  awk -v begin="$BEGIN_MARK" -v end="$END_MARK" -v snippet="$SNIPPET_FILE" '
    $0 == begin {
      while ((getline line < snippet) > 0) {
        print line
      }
      close(snippet)
      skipping = 1
      next
    }
    skipping && $0 == end { skipping = 0; next }
    skipping { next }
    { print }
  ' "$file" > "$tmp"

  cat "$tmp" > "$file"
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

validate_config_dir

AGENTS_FILE="$CONFIG_DIR/AGENTS.md"
SNIPPET_FILE="$SCRIPT_DIR/AGENTS.snippet.md"

validate_sources

refuse_symlink "$CONFIG_DIR"

say "OpenCode config: $CONFIG_DIR"

for agent in reviewer debugger implementer; do
  install_file "$SCRIPT_DIR/agents/${agent}.md" "$CONFIG_DIR/agents/${agent}.md"
done

install_file \
  "$SCRIPT_DIR/skills/${SKILL_ID}/SKILL.md" \
  "$CONFIG_DIR/skills/${SKILL_ID}/SKILL.md"

refuse_symlink_under_config "$AGENTS_FILE"

STATE="$(block_state "$AGENTS_FILE")"

case "$STATE" in
  current)
    say "Rule up to date: $AGENTS_FILE"
    ;;
  malformed)
    fail "AGENTS.md has an incomplete, reordered, or non-exact auto-opencode block; fix the markers first"
    ;;
  stale)
    backup_path "$AGENTS_FILE"
    say "Update rule: $AGENTS_FILE"
    if [ "$DRY_RUN" -eq 1 ]; then
      say "DRY: replace the auto-opencode block in $AGENTS_FILE"
    else
      replace_block "$AGENTS_FILE"
    fi
    ;;
  unmarked)
    say "Rule already mentioned in $AGENTS_FILE without markers; skipping."
    say "Add the markers from AGENTS.snippet.md if you want future updates."
    ;;
  none)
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
    ;;
  absent)
    say "Append rule: $AGENTS_FILE"
    if [ "$DRY_RUN" -eq 1 ]; then
      say "DRY: create $AGENTS_FILE from $SNIPPET_FILE"
    else
      mkdir -p -- "$CONFIG_DIR"
      cat "$SNIPPET_FILE" > "$AGENTS_FILE"
    fi
    ;;
  *)
    fail "unexpected AGENTS.md state: $STATE"
    ;;
esac

if [ "$DRY_RUN" -eq 1 ]; then
  say "Dry run complete; config files were not modified."
else
  say "Done. Run: opencode reload"
fi
