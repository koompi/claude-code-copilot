#!/usr/bin/env bash
# claude-code-copilot installer
#
# Installs copilot-ask / copilot-models / copilot-stats CLI helpers,
# the copilot.md delegation rules, a claude-cop shell fallback function,
# and patches ~/.claude/settings.json for autonomous Copilot use.
#
# Idempotent — re-runnable any time. Marker blocks let the uninstaller
# cleanly remove everything this script added.
#
# Prereqs: gh (authenticated), jq, curl. Claude Code is optional — the
#   copilot-* helpers work standalone, but claude-cop obviously needs
#   the `claude` binary on PATH.
#
# Usage:
#   ./scripts/install.sh                       # from a clone
#   curl -fsSL https://raw.githubusercontent.com/koompi/claude-code-copilot/main/install.sh | bash
set -euo pipefail

# ---- locate source ------------------------------------------------------
# Works whether this is run from a clone (scripts/install.sh) or from the
# repo root (./install.sh symlink).
SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

BIN_SRC="$REPO_ROOT/bin"
RULES_SRC="$REPO_ROOT/rules"

BIN_DIR="${HOME}/.local/bin"
CLAUDE_DIR="${HOME}/.claude"
RULES_DIR="${CLAUDE_DIR}/rules"
SETTINGS="${CLAUDE_DIR}/settings.json"
CLAUDE_MD="${CLAUDE_DIR}/CLAUDE.md"

MARKER_BEGIN="# >>> claude-code-copilot >>>"
MARKER_END="# <<< claude-code-copilot <<<"

log() { printf '  %s\n' "$*"; }
ok()  { printf '\e[32m✓\e[0m %s\n' "$*"; }
warn(){ printf '\e[33m!\e[0m %s\n' "$*"; }
die() { printf '\e[31m✗\e[0m %s\n' "$*" >&2; exit 1; }

# ---- preflight ----------------------------------------------------------
command -v gh   >/dev/null || die "gh not found — install GitHub CLI"
command -v jq   >/dev/null || die "jq not found"
command -v curl >/dev/null || die "curl not found"

[[ -n "$(gh auth token 2>/dev/null)" ]] \
  || die "gh not authenticated — run 'gh auth login' (grant Copilot scope)"

command -v claude >/dev/null \
  || warn "'claude' (Claude Code) not on PATH — copilot-ask still works, but claude-cop won't"

mkdir -p "$BIN_DIR" "$RULES_DIR"

# ---- 1. install CLI helpers --------------------------------------------
for f in copilot-ask copilot-models copilot-stats; do
  [[ -f "$BIN_SRC/$f" ]] || die "missing $BIN_SRC/$f — bad checkout?"
  install -m 755 "$BIN_SRC/$f" "$BIN_DIR/$f"
  ok "installed $f → $BIN_DIR"
done

# ---- 2. install rules file ---------------------------------------------
if [[ -f "$RULES_SRC/copilot.md" ]]; then
  install -m 644 "$RULES_SRC/copilot.md" "$RULES_DIR/copilot.md"
  ok "installed rules/copilot.md"
fi

# ---- 3. wire copilot.md into CLAUDE.md ---------------------------------
if [[ -f "$CLAUDE_MD" ]]; then
  if ! grep -q 'rules/copilot.md' "$CLAUDE_MD"; then
    printf '\n@include .claude/rules/copilot.md\n' >> "$CLAUDE_MD"
    ok "added @include for copilot.md"
  else
    log "CLAUDE.md already includes copilot.md"
  fi
else
  warn "no ~/.claude/CLAUDE.md found — create one and add '@include .claude/rules/copilot.md'"
fi

# ---- 4. patch shell rc (zsh + bash) with claude-cop block --------------
patch_rc() {
  local rc="$1"
  [[ -f "$rc" ]] || return 0
  if grep -Fq "$MARKER_BEGIN" "$rc"; then
    log "$(basename "$rc") already has claude-cop block"
    return 0
  fi
  cat >> "$rc" <<RC

$MARKER_BEGIN
# claude-cop: run Claude Code against the GitHub Copilot API.
# Burns Copilot quota instead of Anthropic Max — use when you hit
# Anthropic rate limits. Installed by claude-code-copilot.
claude-cop() {
  local token
  token="\$(gh auth token 2>/dev/null)"
  if [[ -z "\$token" ]]; then
    echo "claude-cop: no gh token — run 'gh auth login'" >&2
    return 1
  fi
  ANTHROPIC_BASE_URL="https://api.githubcopilot.com" \\
  ANTHROPIC_AUTH_TOKEN="\$token" \\
  ANTHROPIC_MODEL="claude-sonnet-4.6" \\
  ANTHROPIC_CUSTOM_HEADERS=\$'Copilot-Integration-Id: vscode-chat\\nEditor-Version: vscode/1.95.0' \\
    claude --model claude-sonnet-4.6 "\$@"
}
claude-cop-opus() {
  ANTHROPIC_MODEL="claude-opus-4.6" claude-cop --model claude-opus-4.6 "\$@"
}
$MARKER_END
RC
  ok "appended claude-cop block to $(basename "$rc")"
}
patch_rc "$HOME/.zshrc"
patch_rc "$HOME/.bashrc"

# ---- 5. patch settings.json --------------------------------------------
if [[ -f "$SETTINGS" ]]; then
  tmp="$(mktemp)"
  jq '
    .permissions = (.permissions // {})
    | .permissions.allow = ((.permissions.allow // []) + [
        "Bash(copilot-ask *)",
        "Bash(copilot-models *)",
        "Bash(copilot-models)",
        "Bash(copilot-stats *)",
        "Bash(copilot-stats)"
      ] | unique)
    | .permissions.defaultMode = "auto"
    | .skipAutoPermissionPrompt = true
    | .useAutoModeDuringPlan = true
    | .proactive = ((.proactive // {}) + {autoEnable: true})
  ' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
  ok "patched settings.json (auto mode + copilot-* allowlist)"
else
  warn "no ~/.claude/settings.json — skipping autonomy patch"
  warn "(Claude Code will create one on first run; re-run this installer after that)"
fi

# ---- 6. PATH hint -------------------------------------------------------
case ":$PATH:" in
  *":$BIN_DIR:"*) : ;;
  *) warn "$BIN_DIR is not on PATH — add to your shell rc:"
     warn "  export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac

cat <<MSG

Installed. Verify:
  copilot-ask -m claude-sonnet-4.6 "say ok"
  copilot-models
  exec \$SHELL && type claude-cop
MSG
