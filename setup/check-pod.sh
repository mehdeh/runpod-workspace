#!/usr/bin/env bash
# Validate shared uv venv and the selected Template's torch on CPU/GPU Pods.
set -euo pipefail
WS="${WORKSPACE_ROOT:-/workspace}"
PY="$WS/venvs/phd-id/bin/python"
REQUIRE_GPU=0
for arg in "$@"; do
  case "$arg" in
    --require-gpu) REQUIRE_GPU=1 ;;
    -h|--help) echo "Usage: check-pod.sh [--require-gpu]"; exit 0 ;;
    *) echo "Unknown argument: $arg" >&2; exit 2 ;;
  esac
done
[ -x "$PY" ] || { echo "uv environment missing: $PY" >&2; exit 1; }
echo "Pod: ${RUNPOD_POD_ID:-unknown}; DC: ${RUNPOD_DC_ID:-unknown}"
echo "Python: $("$PY" --version 2>&1)"
if command -v nvidia-smi >/dev/null 2>&1; then
  nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv
  GPU=1
else
  echo "No NVIDIA GPU visible (normal on CPU Pods)."
  GPU=0
fi
REQUIRE_GPU="$REQUIRE_GPU" GPU="$GPU" "$PY" - <<'PY'
import os, sys
try:
    import torch
except Exception as e:
    print("Cannot import Template-provided torch:", repr(e)); sys.exit(2)
print("torch:", torch.__version__)
print("torch CUDA:", torch.version.cuda)
print("cuda available:", torch.cuda.is_available())
if os.environ["REQUIRE_GPU"] == "1" and not torch.cuda.is_available():
    print("GPU requested but CUDA is unavailable."); sys.exit(3)
if torch.cuda.is_available():
    for i in range(torch.cuda.device_count()):
        print(i, torch.cuda.get_device_name(i), torch.cuda.get_device_capability(i))
    x = torch.randn(128, 128, device="cuda"); y = x @ x
    torch.cuda.synchronize()
    print("CUDA matmul OK:", tuple(y.shape))
else:
    x = torch.randn(128, 128); print("CPU matmul OK:", tuple((x @ x).shape))
PY
