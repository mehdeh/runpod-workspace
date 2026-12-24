#!/usr/bin/env bash
# Source this file: source /workspace/bootstrap.sh
# Laptop uses Conda; RunPod uses a persistent uv venv.
if [ -n "${_RUNPOD_KIT_SHELL_READY:-}" ]; then
  return 0 2>/dev/null || true
  exit 0
fi

WS="${WORKSPACE_ROOT:-/workspace}"
_rp_self="${BASH_SOURCE[0]:-$0}"
_rp_self="$(readlink -f "$_rp_self" 2>/dev/null || echo "$_rp_self")"
SETUP="$(cd "$(dirname "$_rp_self")" && pwd -P)"
VENV="$WS/venvs/phd-id"
TOOLS_BIN="$WS/tools"

_ws_sourced=0
(return 0 2>/dev/null) && _ws_sourced=1

if [ ! -d "$WS" ]; then
  echo "error: Network Volume not mounted at $WS" >&2
  return 1 2>/dev/null || exit 1
fi

mkdir -p "$HOME/.ssh" "$HOME/.runpod-kit"
chmod 700 "$HOME/.ssh" 2>/dev/null || true

# Pod -> GitHub key: keep private key on Network Volume and copy to ephemeral HOME.
KEY="$WS/.secrets/ssh/phd_intrinsic_dimension"
if [ -f "$KEY" ]; then
  install -m 600 "$KEY" "$HOME/.ssh/phd_intrinsic_dimension"
  [ ! -f "$KEY.pub" ] || install -m 644 "$KEY.pub" "$HOME/.ssh/phd_intrinsic_dimension.pub"
  if [ ! -f "$HOME/.ssh/config" ] || ! grep -q "IdentityFile ~/.ssh/phd_intrinsic_dimension" "$HOME/.ssh/config"; then
    cat >> "$HOME/.ssh/config" <<EOF

# >>> runpod-workspace github >>>
Host github.com
  HostName github.com
  User git
  IdentityFile ~/.ssh/phd_intrinsic_dimension
  IdentitiesOnly yes
  StrictHostKeyChecking yes
  UserKnownHostsFile $WS/.secrets/ssh/known_hosts
# <<< runpod-workspace github <<<
EOF
    chmod 600 "$HOME/.ssh/config"
  fi
fi

if [ ! -f "$HOME/.runpod-kit/restored" ] || [ "${RUNPOD_KIT_FORCE:-0}" = "1" ]; then
  if [ -f "$SETUP/post_start.sh" ]; then
    bash "$SETUP/post_start.sh" || echo "warning: post_start.sh returned $?" >&2
  fi
fi

case ":$PATH:" in
  *":$TOOLS_BIN:"*) ;;
  *) export PATH="$TOOLS_BIN:$PATH" ;;
esac
if [ -d "$WS/.local/bin" ]; then
  case ":$PATH:" in
    *":$WS/.local/bin:"*) ;;
    *) export PATH="$WS/.local/bin:$PATH" ;;
  esac
fi

export WORKSPACE_ROOT="$WS"
export UV_PROJECT_ENVIRONMENT="$VENV"
if [ -x "$VENV/bin/python" ]; then
  source "$VENV/bin/activate"
else
  echo "warning: uv venv missing at $VENV; run bash $SETUP/install-uv-env.sh" >&2
fi

export LANG="${LANG:-C.UTF-8}"
export LC_ALL="${LC_ALL:-C.UTF-8}"
_RUNPOD_KIT_SHELL_READY=1

if [ "$_ws_sourced" -eq 0 ]; then
  echo "note: bootstrap was executed, not sourced. Run 'source /workspace/bootstrap.sh' in this terminal to activate uv."
fi
