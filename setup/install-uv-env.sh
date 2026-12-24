#!/usr/bin/env bash
# Install uv and create the persistent RunPod environment on Network Volume.
set -euo pipefail
WS="${WORKSPACE_ROOT:-/workspace}"
UV_BIN="$WS/tools/uv"
VENV="$WS/venvs/phd-id"
PYTHON_VERSION="${RUNPOD_PYTHON_VERSION:-3.12}"

[ -d "$WS" ] || { echo "error: $WS is not mounted" >&2; exit 1; }
mkdir -p "$WS/tools" "$WS/venvs" "$WS/repos" "$WS/datasets" "$WS/checkpoints" "$WS/artifacts" "$WS/logs" "$WS/.secrets"
chmod 700 "$WS/.secrets"

if [ ! -x "$UV_BIN" ]; then
  command -v curl >/dev/null || { echo "curl is required" >&2; exit 1; }
  curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR="$WS/tools" UV_NO_MODIFY_PATH=1 sh
fi

if [ ! -x "$VENV/bin/python" ]; then
  "$UV_BIN" venv --python "$PYTHON_VERSION" --system-site-packages "$VENV"
fi

"$UV_BIN" --version
"$VENV/bin/python" --version
"$VENV/bin/python" - <<'PY'
import importlib.util, sys
print("Python:", sys.version.split()[0])
for name in ("torch", "numpy", "yaml"):
    print(f"{name}:", "available" if importlib.util.find_spec(name) else "missing")
if importlib.util.find_spec("torch"):
    import torch
    print("Torch:", torch.__version__, "CUDA build:", torch.version.cuda)
    print("CUDA available (False expected on CPU Pods):", torch.cuda.is_available())
PY
echo "RunPod environment ready: $VENV"
echo "Activate with: source /workspace/bootstrap.sh"
