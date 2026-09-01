#!/usr/bin/env bash
# Optional RunPod container start command (replaces image CMD):
#   /workspace/runpod-kit/setup/runpod-start-wrapper.sh
# Restores git/gh/ssh from the volume, then hands off to the image's /start.sh
# (Jupyter, inbound SSH, sleep infinity). Works on CPU and GPU images.
set -euo pipefail
SETUP="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
if [ -f "$SETUP/post_start.sh" ]; then
  bash "$SETUP/post_start.sh" || echo "warning: post_start.sh failed" >&2
fi
if [ -x /start.sh ]; then
  exec /start.sh
fi
echo "error: /start.sh not found; set this wrapper as the Pod start command only on RunPod official images" >&2
exit 1
