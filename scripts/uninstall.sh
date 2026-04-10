#!/usr/bin/env bash
# claude-code-copilot uninstaller — reverses what scripts/install.sh did.
#
# Removes:
#   - ~/.local/bin/copilot-{ask,models,stats}
#   - ~/.claude/rules/copilot.md
#   - @include .claude/rules/copilot.md line in ~/.claude/CLAUDE.md
#   - claude-cop marker block in ~/.zshrc / ~/.bashrc
#   - autonomy flags + copilot-* allow rules in ~/.claude/settings.json
#
# Does NOT remove:
#   - gh authentication
#   - Claude Code itself
#   - ~/.claude/copilot-asks.log  (use --purge-log to delete)
set -euo pipefail

PURGE_LOG=0
[[ "${1:-}" == "--purge-log" ]] && PURGE_LOG=1

BIN_DIR="${HOME}/.local/bin"
CLAUDE_DIR="${HOME}/.claude"
RULES_DIR="${CLAUDE_DIR}/rules"
SETTINGS="${CLAUDE_DIR}/settings.json"
CLAUDE_MD="${CLAUDE_DIR}/CLAUDE.md"
LOG="${CLAUDE_DIR}/copilot-asks.log"

MARKER_BEGIN="# >>> claude-code-copilot >>>"
MARKER_END="# <<< claude-code-copilot <<<"

ok()  { printf '\e[32m-\e[0m %s\n' "$*"; }
log() { printf '  %s\n' "$*"; }

# ---- 1. remove CLI helpers ---------------------------------------------
for f in copilot-ask copilot-models copilot-stats; do
  if [[ -f "$BIN_DIR/$f" ]]; then
    rm -f "$BIN_DIR/$f"
    ok "removed $BIN_DIR/$f"
  fi
done

# ---- 2. remove rules file ----------------------------------------------
if [[ -f "$RULES_DIR/copilot.md" ]]; then
  rm -f "$RULES_DIR/copilot.md"
  ok "removed $RULES_DIR/copilot.md"
fi

# ---- 3. remove @include line from CLAUDE.md ----------------------------
if [[ -f "$CLAUDE_MD" ]] && grep -q 'rules/copilot.md' "$CLAUDE_MD"; then
  tmp="$(mktemp)"
  grep -v '@include .claude/rules/copilot.md' "$CLAUDE_MD" > "$tmp" && mv "$tmp" "$CLAUDE_MD"
  ok "removed @include from CLAUDE.md"
fi

# ---- 4. strip marker block from shell rcs ------------------------------
strip_rc() {
  local rc="$1"
  [[ -f "$rc" ]] || return 0
  if ! grep -Fq "$MARKER_BEGIN" "$rc"; then return 0; fi
  tmp="$(mktemp)"
  awk -v b="$MARKER_BEGIN" -v e="$MARKER_END" '
    $0 == b { skip = 1; next }
    $0 == e { skip = 0; next }
    !skip   { print }
  ' "$rc" > "$tmp" && mv "$tmp" "$rc"
  ok "stripped claude-cop block from $(basename "$rc")"
}
strip_rc "$HOME/.zshrc"
strip_rc "$HOME/.bashrc"

# ---- 5. revert settings.json -------------------------------------------
if [[ -f "$SETTINGS" ]]; then
  tmp="$(mktemp)"
  jq '
    if .permissions.allow then
      .permissions.allow |= map(select(
        . != "Bash(copilot-ask *)" and
        . != "Bash(copilot-models *)" and
        . != "Bash(copilot-models)" and
        . != "Bash(copilot-stats *)" and
        . != "Bash(copilot-stats)"
      ))
    else . end
    | del(.permissions.defaultMode)
    | del(.skipAutoPermissionPrompt)
    | del(.useAutoModeDuringPlan)
    | del(.proactive.autoEnable)
    | if (.proactive // {}) == {} then del(.proactive) else . end
  ' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
  ok "reverted settings.json (autonomy flags + copilot-* allowlist removed)"
fi

# ---- 6. optional log purge ---------------------------------------------
if [[ $PURGE_LOG -eq 1 && -f "$LOG" ]]; then
  rm -f "$LOG"
  ok "removed $LOG"
fi

echo
echo "Uninstalled. Restart your shell (or 'exec \$SHELL') to drop claude-cop."
