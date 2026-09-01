#!/usr/bin/env bash
# Activate the volume conda env and (once per pod) restore ephemeral $HOME.
#
# First shell on a new pod — source, do not execute:
#   source /workspace/bootstrap.sh
#
# Executing with `bash bootstrap.sh` still restores files, but conda activate
# cannot stick in the caller. New interactive shells (including tmux/screen)
# pick up conda via ~/.bashrc after restore.
#
# This file is sourced from ~/.bashrc; it must not loop and must be cheap
# after the first restore.

# Guard: only skip if *this* shell already finished bootstrap (not inherited
# from a parent). Using an exported env var would skip conda in tmux children.
if [ -n "${_RUNPOD_KIT_SHELL_READY:-}" ]; then
  return 0 2>/dev/null || true
  exit 0
fi

WS="${WORKSPACE_ROOT:-/workspace}"
_rp_self="${BASH_SOURCE[0]:-$0}"
_rp_self="$(readlink -f "$_rp_self" 2>/dev/null || echo "$_rp_self")"
SETUP="$(cd "$(dirname "$_rp_self")" && pwd -P)"
CONDA_ENV_NAME="${RUNPOD_CONDA_ENV:-myenv}"
CONDA_PREFIX_WANT="$WS/miniconda3/envs/$CONDA_ENV_NAME"

_ws_sourced=0
(return 0 2>/dev/null) && _ws_sourced=1

# Restore $HOME once per pod (stamp lives in ephemeral home).
if [ ! -f "${HOME}/.runpod-kit/restored" ] || [ "${RUNPOD_KIT_FORCE:-0}" = "1" ]; then
  if [ -f "$SETUP/post_start.sh" ]; then
    bash "$SETUP/post_start.sh" || echo "warning: post_start.sh returned $?" >&2
  fi
fi

TOOLS_BIN="$WS/.local/bin"
if [ -d "$TOOLS_BIN" ]; then
  case ":$PATH:" in
    *":$TOOLS_BIN:"*) ;;
    *) export PATH="$TOOLS_BIN:$PATH" ;;
  esac
fi

# Fast env: put myenv on PATH. `conda activate` on this NFS volume takes ~30s
# per shell and is not required for python/pip. Set RUNPOD_CONDA_ACTIVATE=1 to
# force a full activate (conda hooks / PS1 from conda).
if [ -f "$WS/miniconda3/etc/profile.d/conda.sh" ]; then
  # shellcheck disable=SC1091
  source "$WS/miniconda3/etc/profile.d/conda.sh"
fi
if [ -x "$CONDA_PREFIX_WANT/bin/python" ]; then
  if [ "${RUNPOD_CONDA_ACTIVATE:-0}" = "1" ]; then
    conda activate "$CONDA_PREFIX_WANT"
  else
    case ":$PATH:" in
      *":$CONDA_PREFIX_WANT/bin:"*) ;;
      *) export PATH="$CONDA_PREFIX_WANT/bin:$PATH" ;;
    esac
    export CONDA_PREFIX="$CONDA_PREFIX_WANT"
    export CONDA_DEFAULT_ENV="$CONDA_ENV_NAME"
    export CONDA_PROMPT_MODIFIER="(${CONDA_ENV_NAME}) "
    export CONDA_EXE="${CONDA_EXE:-$WS/miniconda3/bin/conda}"
    export CONDA_PYTHON_EXE="${CONDA_PYTHON_EXE:-$WS/miniconda3/bin/python}"
    case "$-" in
      *i*)
        case "${PS1:-}" in
          *"($CONDA_ENV_NAME)"*) ;;
          *) PS1="($CONDA_ENV_NAME) ${PS1:-}" ;;
        esac
        ;;
    esac
  fi
fi

export WORKSPACE_ROOT="$WS"
export RUNPOD_CONDA_ENV="$CONDA_ENV_NAME"
# C.UTF-8 is always present on Ubuntu images; en_US.UTF-8 often is not.
export LANG="${LANG:-C.UTF-8}"
export LC_ALL="${LC_ALL:-C.UTF-8}"

# Unexported: children (tmux) must run this file themselves via bashrc.
_RUNPOD_KIT_SHELL_READY=1

if [ "$_ws_sourced" -eq 0 ]; then
  echo "note: this script was executed, not sourced."
  echo "      files are restored; this shell does not have ${CONDA_ENV_NAME} on PATH."
  echo "      in THIS terminal run:"
  echo "        source /workspace/bootstrap.sh"
  echo "      new tmux/screen panes pick up ${CONDA_ENV_NAME} via ~/.bashrc; no extra bootstrap needed."
fi
