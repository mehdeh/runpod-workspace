#!/usr/bin/env bash
# Install a CUDA PyTorch wheel into the volume conda env.
#
# One env on the Network Volume is shared by every pod. The default wheel is
# cu128 so Ampere / Ada / Hopper / Blackwell (sm_120) all work, as long as the
# pod driver is CUDA 12.8+ (typical on current RunPod GPU images).
#
#   bash /workspace/runpod-kit/setup/install-torch.sh
#
# Override pins only when a future GPU needs a newer CUDA index:
#   RUNPOD_TORCH_CUDA=cu130 RUNPOD_TORCH=2.14.0 \
#   RUNPOD_TORCHVISION=0.29.0 RUNPOD_TORCHAUDIO=2.14.0 \
#     bash /workspace/runpod-kit/setup/install-torch.sh
#
# Do not run this from bootstrap: it downloads several GB onto NFS.
set -euo pipefail

WS="${WORKSPACE_ROOT:-/workspace}"
CONDA_ENV_NAME="${RUNPOD_CONDA_ENV:-myenv}"
PIP="$WS/miniconda3/envs/$CONDA_ENV_NAME/bin/pip"

CUDA_TAG="${RUNPOD_TORCH_CUDA:-cu128}"
TORCH_VER="${RUNPOD_TORCH:-2.11.0}"
VISION_VER="${RUNPOD_TORCHVISION:-0.26.0}"
AUDIO_VER="${RUNPOD_TORCHAUDIO:-2.11.0}"
INDEX_URL="${RUNPOD_TORCH_INDEX:-https://download.pytorch.org/whl/${CUDA_TAG}}"

if [ ! -x "$PIP" ]; then
  echo "error: $CONDA_ENV_NAME pip not found at $PIP" >&2
  echo "source /workspace/bootstrap.sh first, or create the env on the volume." >&2
  exit 1
fi

echo "== install torch into $CONDA_ENV_NAME =="
echo "index:  $INDEX_URL"
echo "pins:   torch==$TORCH_VER  torchvision==$VISION_VER  torchaudio==$AUDIO_VER"
echo "(several GB; Network Volume install can take 10–20 minutes)"

"$PIP" install --upgrade \
  "torch==${TORCH_VER}" \
  "torchvision==${VISION_VER}" \
  "torchaudio==${AUDIO_VER}" \
  --index-url "$INDEX_URL"

echo ""
echo "done. Verify with:"
echo "  bash /workspace/runpod-kit/setup/check-pod.sh --require-gpu"
