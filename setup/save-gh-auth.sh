#!/usr/bin/env bash
# Copy current-pod GitHub CLI auth back onto the network volume.
# Run AFTER `gh auth login` or `gh auth refresh`.
set -euo pipefail
WS="${WORKSPACE_ROOT:-/workspace}"
mkdir -p "$WS/.secrets/gh"
if [ ! -d "$HOME/.config/gh" ]; then
  echo "error: $HOME/.config/gh not found; run gh auth login first" >&2
  exit 1
fi
cp -f "$HOME/.config/gh/"* "$WS/.secrets/gh/"
chmod 600 "$WS/.secrets/gh/"* 2>/dev/null || true
echo "saved gh auth to $WS/.secrets/gh"
command -v gh >/dev/null 2>&1 && gh auth status
