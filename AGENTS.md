# AGENTS.md — RunPod workspace kit

This is the generic RunPod bootstrap kit. User projects live under `/workspace/repos/`.

## Environment separation

- Laptop development environment uses **Conda**. Do not replace it with uv.
- RunPod uses **uv + venv** at `/workspace/venvs/phd-id`.
- The RunPod venv is created with `--system-site-packages` to reuse PyTorch/CUDA supplied by the selected RunPod Template.
- Do not assume Conda exists on RunPod or uv exists on the laptop.
- PyTorch is owned by the Template. Never let project dependency sync replace or upgrade Torch/torchvision/torchaudio in the shared venv.
- If a Torch/CUDA mismatch occurs, select a compatible Template/GPU; do not mutate the shared wheel blindly.

## Required operating rules

- Use `source /workspace/bootstrap.sh` in interactive shells.
- Keep code, venv, selected data/checkpoints and artifacts on Network Volume for now. Do not add automatic local-Pod staging.
- Source changes flow laptop -> GitHub push -> RunPod `git pull --ff-only`.
- Never commit secrets, credentials, keys, datasets, checkpoints or experiment output.
- Use one working tree per concurrent Pod.

## Cost policy — MUST FOLLOW

- CPU Pod: lowest currently available price that meets required vCPU/RAM/data-center needs.
- GPU Pod: lowest currently available price that meets VRAM, compute capability, driver/CUDA and measured performance needs.
- Escalate only when lower-priced compute cannot satisfy requirements. Compare prices among sufficient candidates at deployment time.
- Avoid unnecessary concurrent Pods.
- When requested work/tests finish, confirm no active jobs and ensure outputs are persisted, then **stop the Pod** unless the user explicitly asks otherwise.
- Never stop a Pod with active work or unsaved output.

## Before each GPU run

1. Check actual GPU and driver.
2. Confirm Template Torch and CUDA versions.
3. Run `setup/check-pod.sh --require-gpu`.
4. Run a small CUDA smoke test.
5. Record commit SHA, config, Pod/GPU, Python/Torch/CUDA versions and output location.

## Do not

- Assume CPU Pods have CUDA.
- Install/upgrade/downgrade Torch in the shared venv.
- Launch expensive GPUs without checking cheaper suitable candidates and current availability.
- Leave Pods running after work completes.
- Put project experiment logic in this generic kit.
