#!/usr/bin/env bash
# claude-code-copilot one-shot installer.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/koompi/claude-code-copilot/main/install.sh | bash
#
# Clones the repo to ~/.local/share/claude-code-copilot, then runs
# scripts/install.sh from that clone. Re-running pulls the latest main
# and re-applies — idempotent.
set -euo pipefail

REPO="https://github.com/koompi/claude-code-copilot.git"
DEST="${CLAUDE_COPILOT_HOME:-$HOME/.local/share/claude-code-copilot}"

ok()  { printf '\e[32m✓\e[0m %s\n' "$*"; }
die() { printf '\e[31m✗\e[0m %s\n' "$*" >&2; exit 1; }

command -v git >/dev/null || die "git not found"

if [[ -d "$DEST/.git" ]]; then
  ok "updating existing clone at $DEST"
  git -C "$DEST" fetch --quiet origin
  git -C "$DEST" reset --hard --quiet origin/main
else
  ok "cloning to $DEST"
  mkdir -p "$(dirname "$DEST")"
  git clone --quiet "$REPO" "$DEST"
fi

exec bash "$DEST/scripts/install.sh"
