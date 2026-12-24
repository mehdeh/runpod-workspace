#!/usr/bin/env bash
# PyTorch is supplied by the selected RunPod Template, not installed into the
# persistent uv environment. This guard intentionally prevents legacy installs.
set -euo pipefail
cat >&2 <<'EOF'
This legacy installer is disabled.

RunPod now uses uv + venv at /workspace/venvs/phd-id.
PyTorch/CUDA comes from the selected Pod Template and is exposed via
--system-site-packages. Do not install/upgrade/downgrade Torch in this shared
venv. Select a Template compatible with the GPU and verify with:
  source /workspace/bootstrap.sh
  bash /workspace/runpod-kit/setup/check-pod.sh --require-gpu
EOF
exit 2
