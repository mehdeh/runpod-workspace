#!/usr/bin/env bash
# Download GitHub CLI into $WORKSPACE_ROOT/.local/bin/gh if missing.
# Safe to re-run; skips when the binary already exists unless RUNPOD_KIT_FORCE=1.
set -euo pipefail
WS="${WORKSPACE_ROOT:-/workspace}"
DEST="$WS/.local/bin/gh"
if [ -x "$DEST" ] && [ "${RUNPOD_KIT_FORCE:-0}" != "1" ]; then
  echo "gh already at $DEST"
  exit 0
fi

arch="$(uname -m)"
case "$arch" in
  x86_64|amd64) gh_arch=amd64 ;;
  aarch64|arm64) gh_arch=arm64 ;;
  *) echo "error: unsupported arch $arch" >&2; exit 1 ;;
esac

ver="${GH_VERSION:-}"
if [ -z "$ver" ]; then
  ver="$(curl -fsSL https://api.github.com/repos/cli/cli/releases/latest \
    | sed -n 's/.*"tag_name": "v\([^"]*\)".*/\1/p' | head -n1)"
fi
if [ -z "$ver" ]; then
  echo "error: could not resolve latest gh version" >&2
  exit 1
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
url="https://github.com/cli/cli/releases/download/v${ver}/gh_${ver}_linux_${gh_arch}.tar.gz"
echo "downloading $url"
curl -fsSL "$url" -o "$tmp/gh.tgz"
tar -xzf "$tmp/gh.tgz" -C "$tmp"
mkdir -p "$WS/.local/bin"
install -m 0755 "$tmp/gh_${ver}_linux_${gh_arch}/bin/gh" "$DEST"
echo "installed $DEST ($ver $gh_arch)"
