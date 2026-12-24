#!/usr/bin/env bash
# Restore git/ssh/gh/conda-home and install pod-local tools from the network volume.
# Safe to run with `bash`; does NOT activate conda in the caller (see bootstrap.sh).
set -euo pipefail

WS="${WORKSPACE_ROOT:-/workspace}"
SECRETS="$WS/.secrets"
SETUP="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
KIT="$(cd "$SETUP/.." && pwd -P)"
STAMP="${HOME}/.runpod-kit/restored"
FORCE="${RUNPOD_KIT_FORCE:-0}"

if [ ! -d "$WS" ]; then
  echo "error: workspace not found at $WS" >&2
  exit 1
fi

if [ -f "$STAMP" ] && [ "$FORCE" != "1" ]; then
  echo "runpod-kit: already restored this pod (rm $STAMP or RUNPOD_KIT_FORCE=1 to redo)"
  exit 0
fi

mkdir -p "$HOME/.ssh" "$HOME/.config" "$HOME/.runpod-kit"
chmod 700 "$HOME/.ssh" 2>/dev/null || true

# Keep RunPod's authorized_keys (incoming SSH) untouched. Restore only the
# dedicated Pod -> GitHub identity from Network Volume into ephemeral HOME.
if [ -f "$SECRETS/ssh/phd_intrinsic_dimension" ]; then
  install -m 600 "$SECRETS/ssh/phd_intrinsic_dimension" "$HOME/.ssh/phd_intrinsic_dimension"
  if [ -f "$SECRETS/ssh/phd_intrinsic_dimension.pub" ]; then
    install -m 644 "$SECRETS/ssh/phd_intrinsic_dimension.pub" "$HOME/.ssh/phd_intrinsic_dimension.pub"
  fi
fi

if [ -f "$SECRETS/ssh/config" ]; then
  if [ -f "$HOME/.ssh/config" ] && grep -q "runpod-workspace github" "$HOME/.ssh/config" 2>/dev/null; then
    sed -i '/# >>> runpod-workspace github >>>/,/# <<< runpod-workspace github <<</d' "$HOME/.ssh/config"
  fi
  {
    echo ""
    echo "# >>> runpod-workspace github >>>"
    cat "$SECRETS/ssh/config"
    echo "# <<< runpod-workspace github <<<"
  } >> "$HOME/.ssh/config"
  chmod 600 "$HOME/.ssh/config" 2>/dev/null || true
fi

if [ -f "$SECRETS/ssh/known_hosts" ]; then
  touch "$HOME/.ssh/known_hosts"
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    grep -qxF "$line" "$HOME/.ssh/known_hosts" 2>/dev/null || echo "$line" >> "$HOME/.ssh/known_hosts"
  done < "$SECRETS/ssh/known_hosts"
  chmod 644 "$HOME/.ssh/known_hosts" 2>/dev/null || true
fi

if [ -d "$SECRETS/gh" ]; then
  rm -rf "$HOME/.config/gh"
  mkdir -p "$HOME/.config/gh"
  cp -f "$SECRETS/gh/"* "$HOME/.config/gh/" 2>/dev/null || true
  chmod 700 "$HOME/.config/gh" 2>/dev/null || true
  chmod 600 "$HOME/.config/gh/"* 2>/dev/null || true
fi

# Personal git identity lives in .secrets (not in the public kit).
if [ -f "$SECRETS/gitconfig" ]; then
  cp -f "$SECRETS/gitconfig" "$HOME/.gitconfig"
  chmod 644 "$HOME/.gitconfig" 2>/dev/null || true
elif [ -f "$KIT/conf/gitconfig.example" ]; then
  echo "warning: no $SECRETS/gitconfig — copy $KIT/conf/gitconfig.example and edit user.name/email" >&2
fi

if [ -d "$SECRETS/conda/home-conda" ]; then
  mkdir -p "$HOME/.conda"
  cp -a "$SECRETS/conda/home-conda/." "$HOME/.conda/" 2>/dev/null || true
fi

if [ -f "$KIT/conf/tmux.conf" ]; then
  cp -f "$KIT/conf/tmux.conf" "$HOME/.tmux.conf"
fi
if [ -f "$KIT/conf/screenrc" ]; then
  cp -f "$KIT/conf/screenrc" "$HOME/.screenrc"
fi

# Image overlay is ephemeral: tmux/screen/locales must be installed on every new pod.
if command -v apt-get >/dev/null 2>&1; then
  need_pkgs=()
  command -v tmux >/dev/null 2>&1 || need_pkgs+=(tmux)
  command -v screen >/dev/null 2>&1 || need_pkgs+=(screen)
  command -v pandoc >/dev/null 2>&1 || need_pkgs+=(pandoc)
  if ! locale -a 2>/dev/null | grep -qiE '^en_US\.utf-?8$'; then
    need_pkgs+=(locales)
  fi
  dpkg -s apt-utils >/dev/null 2>&1 || need_pkgs+=(apt-utils)
  if [ "${#need_pkgs[@]}" -gt 0 ]; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    apt-get install -y -qq "${need_pkgs[@]}" || echo "warning: apt install ${need_pkgs[*]} failed" >&2
  fi
  if command -v locale-gen >/dev/null 2>&1; then
    if [ -f /etc/locale.gen ] && grep -q '^# *en_US.UTF-8' /etc/locale.gen; then
      sed -i 's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
    fi
    locale-gen en_US.UTF-8 >/dev/null 2>&1 || true
    update-locale LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 >/dev/null 2>&1 || true
  fi
fi
export LANG="${LANG:-C.UTF-8}"
export LC_ALL="${LC_ALL:-C.UTF-8}"

TOOLS_BIN="$WS/.local/bin"
mkdir -p "$TOOLS_BIN"
case ":$PATH:" in
  *":$TOOLS_BIN:"*) ;;
  *) export PATH="$TOOLS_BIN:$PATH" ;;
esac

if [ -x "$SETUP/install-gh.sh" ] && [ ! -x "$TOOLS_BIN/gh" ]; then
  bash "$SETUP/install-gh.sh" || echo "warning: install-gh.sh failed" >&2
fi

if [ -x "$TOOLS_BIN/gh" ] && [ ! -e /usr/local/bin/gh ]; then
  mkdir -p /usr/local/bin
  ln -sfn "$TOOLS_BIN/gh" /usr/local/bin/gh
fi

BASHRC="$HOME/.bashrc"
MARKER="# >>> runpod-workspace >>>"
touch "$BASHRC"
if grep -q "$MARKER" "$BASHRC" 2>/dev/null; then
  sed -i '/# >>> runpod-workspace >>>/,/# <<< runpod-workspace <<</d' "$BASHRC"
fi
cat >> "$BASHRC" << EOF

$MARKER
# Restored from network volume; home directory is ephemeral on RunPod.
export LANG=C.UTF-8
export LC_ALL=C.UTF-8
[ -f $SETUP/bootstrap.sh ] && source $SETUP/bootstrap.sh
# <<< runpod-workspace <<<
EOF

mkdir -p "$(dirname "$STAMP")"
date -u '+%Y-%m-%dT%H:%M:%SZ' > "$STAMP"
echo "runpod-kit: git/gh/ssh restored from $WS"
