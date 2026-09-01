#!/usr/bin/env bash
# Copy ~/.conda (ToS / env registry) back onto the network volume.
# Run after `conda tos accept` or creating a new env, so the next pod does not
# prompt again.
set -euo pipefail
WS="${WORKSPACE_ROOT:-/workspace}"
if [ ! -d "$HOME/.conda" ]; then
  echo "error: $HOME/.conda not found" >&2
  exit 1
fi
mkdir -p "$WS/.secrets/conda/home-conda"
cp -a "$HOME/.conda/." "$WS/.secrets/conda/home-conda/"
echo "saved conda home to $WS/.secrets/conda/home-conda"
