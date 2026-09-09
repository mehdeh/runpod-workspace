#!/usr/bin/env bash
# Sanity-check the current RunPod + volume env. Safe on CPU and GPU pods.
#
#   bash /workspace/runpod-kit/setup/check-pod.sh
#   bash /workspace/runpod-kit/setup/check-pod.sh --require-gpu
#   bash /workspace/runpod-kit/setup/check-pod.sh --quick          # skip torch import (slow on NFS)
#
# Exit 0 if the requested checks pass.
# CPU pod without --require-gpu: OK even when CUDA is unavailable.
# GPU pod: also checks that this torch wheel contains kernels for the live GPU
# (Blackwell sm_120 needs cu128+, not a cu124 wheel).
set -euo pipefail

WS="${WORKSPACE_ROOT:-/workspace}"
CONDA_ENV_NAME="${RUNPOD_CONDA_ENV:-myenv}"
MYENV_PY="$WS/miniconda3/envs/$CONDA_ENV_NAME/bin/python"
EXPECTED_TORCH_PREFIX="${RUNPOD_TORCH_PREFIX:-2.11.0+cu128}"

require_gpu=0
quick=0
for arg in "$@"; do
  case "$arg" in
    --require-gpu) require_gpu=1 ;;
    --quick) quick=1 ;;
    -h|--help)
      sed -n '2,12p' "$0"
      exit 0
      ;;
    *) echo "error: unknown argument: $arg" >&2; exit 2 ;;
  esac
done

failures=0
fail() { echo "error: $*" >&2; failures=$((failures + 1)); }
warn() { echo "warning: $*" >&2; }

echo "== RunPod / workspace check =="
echo "workspace: $WS"
echo "date:      $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
echo "pod id:    ${RUNPOD_POD_ID:-unknown}"
echo "dc:        ${RUNPOD_DC_ID:-unknown}"
echo "cpu:       ${RUNPOD_CPU_COUNT:-?}  mem_gb: ${RUNPOD_MEM_GB:-?}  gpu_count: ${RUNPOD_GPU_COUNT:-?}"

gpu_present=0
if command -v nvidia-smi >/dev/null 2>&1; then
  echo ""
  echo "-- nvidia-smi --"
  if nvidia-smi --query-gpu=index,name,driver_version,memory.total,compute_cap --format=csv,noheader 2>/dev/null; then
    gpu_present=1
    nvidia-smi | grep -E 'Driver Version|CUDA Version' || true
  else
    warn "nvidia-smi exists but could not query a GPU (CPU image with leftover binary?)"
  fi
else
  echo ""
  echo "-- nvidia-smi --"
  echo "not found (CPU pod, or image without NVIDIA driver)"
fi

if [ "$require_gpu" -eq 1 ] && [ "$gpu_present" -eq 0 ]; then
  fail "this check was run with --require-gpu but no GPU is visible"
fi

if [ ! -x "$MYENV_PY" ]; then
  fail "$CONDA_ENV_NAME python not found at $MYENV_PY (source bootstrap or create the env on the volume)"
  echo ""
  echo "result: FAIL ($failures issue(s))"
  exit 1
fi

echo ""
echo "-- $CONDA_ENV_NAME / Python --"
"$MYENV_PY" -c 'import sys; print("python:", sys.version.split()[0])'

if [ "$quick" -eq 1 ]; then
  echo "torch: skipped (--quick)"
  echo ""
  if [ "$failures" -eq 0 ]; then
    echo "result: OK (quick)"
    exit 0
  fi
  echo "result: FAIL ($failures issue(s))"
  exit 1
fi

echo ""
echo "-- $CONDA_ENV_NAME / PyTorch --"
echo "(importing torch from a network volume can take ~30–60s)"
export REQUIRE_GPU="$require_gpu"
export GPU_PRESENT="$gpu_present"
export EXPECTED_TORCH_PREFIX
set +e
"$MYENV_PY" << 'PY'
import os
import sys

require_gpu = os.environ.get("REQUIRE_GPU") == "1"
gpu_present = os.environ.get("GPU_PRESENT") == "1"
expected = os.environ.get("EXPECTED_TORCH_PREFIX", "2.11.0+cu128")

try:
    import torch
except ImportError as exc:
    print(f"error: torch not installed ({exc})")
    sys.exit(2)

print(f"torch:  {torch.__version__}")
print(f"torch cuda build: {torch.version.cuda}")
print(f"cuda available: {torch.cuda.is_available()}")

if expected and not torch.__version__.startswith(expected):
    print(f"warning: expected torch prefix {expected}; got {torch.__version__}")

def sm_tags(cap):
    major, minor = cap
    return (
        f"sm_{major}{minor}",
        f"sm_{major}{minor}a",
        f"compute_{major}{minor}",
        f"compute_{major}{minor}a",
    )

def parse_sm(tag):
    if not tag.startswith("sm_"):
        return None
    digits = tag[3:].rstrip("a")
    if len(digits) < 2 or not digits.isdigit():
        return None
    return int(digits[:-1]), int(digits[-1])

def arch_ok(cap, arch_list):
    names = set(arch_list)
    if any(tag in names for tag in sm_tags(cap)):
        return True
    major, minor = cap
    for tag in arch_list:
        parsed = parse_sm(tag)
        if parsed is None:
            continue
        arch_major, arch_minor = parsed
        # Official wheels omit sm_89; Ada runs sm_86 cubins (same major, minor <= device).
        if arch_major == major and arch_minor <= minor:
            return True
    return False

def mismatch_hint(cap):
    major, minor = cap
    sm = f"sm_{major}{minor}"
    lines = [
        f"error: GPU {sm} is not in this torch wheel's arch list.",
        "The volume conda env is shared across pods; the live GPU must match the wheel.",
    ]
    if major >= 12:
        lines.append(
            "Blackwell (RTX 50 / RTX PRO, sm_12x) needs CUDA 12.8+ kernels (cu128/cu130), not cu124."
        )
    lines.append("Fix: bash /workspace/runpod-kit/setup/install-torch.sh")
    return "\n".join(lines)

if require_gpu or gpu_present:
    if not torch.cuda.is_available():
        print("error: torch.cuda.is_available() is False")
        sys.exit(3)
    n = torch.cuda.device_count()
    print(f"device count: {n}")
    try:
        arch_list = list(torch.cuda.get_arch_list())
    except Exception:
        arch_list = []
    if arch_list:
        print(f"torch arch list: {' '.join(arch_list)}")
    for i in range(n):
        cap = torch.cuda.get_device_capability(i)
        props = torch.cuda.get_device_properties(i)
        print(
            f"  [{i}] {torch.cuda.get_device_name(i)} "
            f"(cap {cap[0]}.{cap[1]}, {props.total_memory // (1024**2)} MiB)"
        )
        if arch_list and not arch_ok(cap, arch_list):
            print(mismatch_hint(cap))
            sys.exit(4)
    try:
        x = torch.randn(256, 256, device="cuda")
        y = x @ x
        torch.cuda.synchronize()
        mean = float(y.abs().mean())
    except RuntimeError as exc:
        msg = str(exc)
        print(f"error: CUDA kernel failed: {msg}")
        if "no kernel image" in msg.lower() and n:
            print(mismatch_hint(torch.cuda.get_device_capability(0)))
        sys.exit(5)
    print(f"matmul ok: shape={tuple(y.shape)} mean_abs={mean:.4f}")
else:
    print("CPU pod: CUDA not required. torch CPU ops are enough for editing/light work.")
    x = torch.randn(64, 64)
    y = x @ x
    print(f"cpu matmul ok: shape={tuple(y.shape)}")
PY
py_exit=$?
set -e
if [ "$py_exit" -ne 0 ]; then
  failures=$((failures + 1))
fi

echo ""
if [ "$failures" -eq 0 ]; then
  if [ "$gpu_present" -eq 1 ]; then
    echo "result: OK — volume env can use this pod's GPU."
  else
    echo "result: OK — CPU pod; use a GPU pod for CUDA training."
  fi
  exit 0
fi
echo "result: FAIL ($failures issue(s))"
exit 1
