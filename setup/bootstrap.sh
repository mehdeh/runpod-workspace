#!/usr/bin/env bash
# Source: source /workspace/bootstrap.sh
# Laptop uses Conda; RunPod uses persistent uv + venv.
set -e
WS="${WORKSPACE_ROOT:-/workspace}"
VENV="$WS/venvs/phd-id"
TOOLS="$WS/tools"
[ -d "$WS" ] || { echo "error: Network Volume not mounted at $WS" >&2; return 1 2>/dev/null || exit 1; }
mkdir -p "$HOME/.ssh" "$HOME/.runpod-kit"
chmod 700 "$HOME/.ssh" 2>/dev/null || true

# Restore the dedicated Pod -> GitHub key to ephemeral HOME.
KEY="$WS/.secrets/ssh/phd_intrinsic_dimension"
if [ -f "$KEY" ]; then
  install -m 600 "$KEY" "$HOME/.ssh/phd_intrinsic_dimension"
  [ ! -f "$KEY.pub" ] || install -m 644 "$KEY.pub" "$HOME/.ssh/phd_intrinsic_dimension.pub"
  cat > "$HOME/.ssh/config" <<EOF
Host github.com
  HostName github.com
  User git
  IdentityFile ~/.ssh/phd_intrinsic_dimension
  IdentitiesOnly yes
  StrictHostKeyChecking yes
  UserKnownHostsFile $WS/.secrets/ssh/known_hosts
EOF
  chmod 600 "$HOME/.ssh/config"
fi

export WORKSPACE_ROOT="$WS"
export PATH="$TOOLS:$VENV/bin:$PATH"
export UV_PROJECT_ENVIRONMENT="$VENV"
if [ ! -x "$VENV/bin/python" ]; then
  echo "warning: uv venv missing; run bash $WS/runpod-kit/setup/install-uv-env.sh" >&2
else
  source "$VENV/bin/activate"
fi

STAMP="$HOME/.runpod-kit/restored"
if [ -x "$WS/runpod-kit/setup/post_start.sh" ] && [ ! -f "$STAMP" ]; then
  bash "$WS/runpod-kit/setup/post_start.sh" || echo "warning: post_start restore failed" >&2
  date -u +%FT%TZ > "$STAMP"
fi
export LANG="${LANG:-C.UTF-8}"
export LC_ALL="${LC_ALL:-C.UTF-8}"
echo "RunPod workspace ready: $VENV"
