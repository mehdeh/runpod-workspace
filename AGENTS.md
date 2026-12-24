# AGENTS.md — RunPod workspace kit

This repository is the generic RunPod bootstrap kit. User project repositories live under `/workspace/repos/`.

## Environment separation

- Laptop development environment uses **Conda**. Do not change it based on this kit.
- RunPod environment uses **uv + venv**, stored on the Network Volume under `/workspace/venvs/phd-id`.
- RunPod venv is created with `--system-site-packages` to reuse PyTorch from the selected RunPod Template.
- PyTorch/CUDA is controlled by the RunPod Template, not by project dependency sync. Never let `uv sync` or `uv pip install` replace Torch/torchvision/torchaudio in the shared environment.
- If a dependency change requires a different Torch/CUDA build, first choose and validate a matching Template/GPU combination; do not mutate the shared wheel blindly.

## Required operating rules

- Use `source /workspace/bootstrap.sh` in interactive shells; do not execute it as a child process if activation must persist.
- Keep code, venv, selected checkpoints/data and artifacts on the Network Volume for now. Do not add local-Pod staging unless explicitly requested later.
- Project code is developed on the laptop, pushed to GitHub, then updated on RunPod using `git pull --ff-only`.
- Never commit secrets, keys, credentials, datasets, model checkpoints or large experiment outputs.
- Use one repo working tree per concurrent Pod; do not let multiple Pods write to the same Git working tree simultaneously.

## Cost policy — MUST FOLLOW

- For CPU Pods, choose the lowest-priced currently available CPU flavor that meets required vCPU/RAM and data-center constraints.
- For GPU Pods, choose the lowest-priced currently available GPU satisfying required VRAM, architecture, CUDA/driver and measured performance requirements.
- Only escalate to higher compute when a lower-priced option cannot meet memory/runtime requirements. Compare prices among candidates at the time of deployment.
- Do not create unnecessary concurrent Pods.
- When the requested run/tests finish, verify there are no active jobs and outputs are safely stored on Network Volume, then **stop the Pod**. Do not leave it running for user convenience unless the user explicitly asks.
- Do not terminate if there is unsaved data or an active job.

## Before every GPU run

1. Read the selected Pod's actual GPU and driver details.
2. Verify the Template's Torch and CUDA versions.
3. Run `setup/check-pod.sh --require-gpu`.
4. Run a small CUDA smoke test.
5. Record Pod/GPU/Template/Torch/CUDA, Git commit and config in the run manifest.

## Do not

- Assume CPU Pods have CUDA. CUDA unavailable on CPU is expected.
- Automatically reinstall/upgrade/downgrade PyTorch in a shared persistent venv.
- Start expensive GPUs without checking cheaper candidates and availability.
- Leave Pods running after work is complete.
- Place project-specific experiment logic in this generic kit.
