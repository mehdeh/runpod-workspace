# Project agent policy: laptop Conda / RunPod uv

Add these rules to the project's `AGENTS.md` or Cursor rules.

## Environments
- Laptop is the primary development environment and uses Conda. Do not replace it with uv.
- RunPod uses a uv venv at `/workspace/venvs/phd-id`.
- The RunPod venv is created with `--system-site-packages` to reuse PyTorch/CUDA supplied by the selected RunPod Template.
- Do not assume Conda is present on RunPod or uv is installed on the laptop.
- Keep shared dependencies in `pyproject.toml` where possible; keep CUDA-specific Torch selection separate.
- Use `uv pip install --python /workspace/venvs/phd-id/bin/python <package>` for RunPod-only additions after reviewing imports.
- Do not run Torch upgrades/reinstalls or dependency syncs that replace Torch/torchvision/torchaudio in the persistent venv. Torch is controlled by the Template.
- Do not install every optional dependency blindly; inspect actual imports and optional groups.

## RunPod workflow
- Work directly on Network Volume for now; do not stage code or venv onto Pod-local storage unless user explicitly re-evaluates this.
- Activate with `source /workspace/bootstrap.sh`.
- Laptop is source of truth: push changes to GitHub from laptop, then RunPod uses `git pull --ff-only`.
- Never commit secrets, datasets, checkpoints, logs or generated run outputs.
- Use one working tree per concurrent Pod.
- Select the cheapest currently available CPU/GPU satisfying actual CPU/RAM/VRAM/architecture/CUDA needs. Escalate only if cheaper options cannot meet measured requirements.
- Before GPU runs, check GPU, driver, Template Torch/CUDA, run `check-pod.sh --require-gpu`, then a small CUDA smoke test.
- When requested work finishes, verify no active job and outputs persisted, then stop the Pod. Do not leave billable compute running unless user asks.

## Run manifest
Record Git commit, dirty status, config/hash, exact command, Pod/GPU or CPU flavor, data center, Python/Torch/CUDA/driver versions, and output/log location.
