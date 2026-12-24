# RunPod persistent workspace bootstrap

A project-agnostic kit for RunPod Pods that share a persistent Network Volume mounted at `/workspace`.

The laptop remains the development/source-of-truth machine. Project code is pushed to GitHub from the laptop and pulled on RunPod. Checkpoints, selected datasets, Python environments and experiment outputs may live on the Network Volume.

## Runtime model

- **Laptop:** Conda (for example, environment `myenv`). Do not change this workflow.
- **RunPod:** `uv` + venv on the Network Volume. The venv is shared by CPU/GPU Pods attached to the same volume.
- **PyTorch/CUDA:** inherited from the selected RunPod PyTorch Template. The uv venv uses `--system-site-packages` to see the Template's packages without reinstalling CUDA wheels.

Keep code and venv on Network Volume for now. Do not add local-Pod staging unless explicitly requested after performance measurements.

## Volume layout

```text
/workspace/
  runpod-kit/                  # this repository
  bootstrap.sh -> runpod-kit/setup/bootstrap.sh
  .secrets/                    # private; never commit
    ssh/...
  tools/                       # uv and optional tools
  venvs/phd-id/                 # uv-managed RunPod environment
  repos/phd-intrinsic-dimension/
  datasets/
  checkpoints/
  artifacts/
  logs/
```

`$HOME` and Pod container disk are ephemeral. Network Volume contents persist across Pod stop/terminate.

## One-time setup

1. Attach Network Volume at `/workspace`.
2. Clone this kit to `/workspace/runpod-kit`.
3. Create private `/workspace/.secrets` and provision the Pod-to-GitHub SSH key; see `docs/ssh.md`.
4. Run on a CPU or GPU Pod based on a PyTorch Template:

   ```bash
   bash /workspace/runpod-kit/setup/install-uv-env.sh
   ```

5. Clone the private project repository after GitHub SSH access is confirmed:

   ```bash
   git clone git@github.com:amirhme2025/phd-intrinsic-dimension.git /workspace/repos/phd-intrinsic-dimension
   ```

6. Link `/workspace/bootstrap.sh` to `/workspace/runpod-kit/setup/bootstrap.sh`.

## Each new Pod / terminal

```bash
source /workspace/bootstrap.sh
```

Use `source`, not `bash`, to activate the venv in the current shell.

The bootstrap restores SSH identity/config to ephemeral `$HOME`, adds persistent uv/venv paths, and activates the RunPod venv. It does not install dependencies or replace PyTorch.

Update project code after laptop changes with `git pull --ff-only`.

## PyTorch Template and CUDA compatibility

Choose a PyTorch Template before creating a GPU Pod. The Template determines Torch and CUDA runtime. The host GPU/driver must also be compatible. Do not assume every Template works with every GPU.

Do not pin a single Torch/CUDA version for all Pods. A CPU Pod may use a different Template from a GPU Pod. In our smoke tests, the CPU Template exposed PyTorch 2.8.0+cu128, while the tested RTX PRO 4000 Blackwell Template exposed PyTorch 2.15.0+cu132. These are observations, not universal defaults. Always check the actual versions and run a tiny CUDA operation before a long job:

```bash
python -c 'import torch; print(torch.__version__, torch.version.cuda, torch.cuda.is_available())'
nvidia-smi
bash /workspace/runpod-kit/setup/check-pod.sh --require-gpu
```

Do not install another Torch wheel into the shared venv to fix a mismatch. Select a compatible Template/GPU combination instead.

## Cost and lifecycle policy — MUST FOLLOW

- Select the cheapest currently available CPU Pod that satisfies required CPU/RAM and data-center constraints.
- Select the cheapest currently available GPU satisfying required VRAM, architecture, CUDA/driver and runtime requirements.
- Escalate compute only when a lower-priced option cannot meet memory/runtime requirements; among sufficient candidates, choose the cheaper one.
- Compare current availability and pricing for the actual Pod product and data center; never rely on hard-coded stale prices.
- After requested work finishes, verify no jobs remain and outputs are on Network Volume, then **stop the Pod** unless the user explicitly asks to keep it running.
- Do not stop/terminate while jobs are active or outputs are unsaved. Do not create unnecessary concurrent Pods.

## CPU / GPU checks

```bash
source /workspace/bootstrap.sh
bash /workspace/runpod-kit/setup/check-pod.sh
bash /workspace/runpod-kit/setup/check-pod.sh --require-gpu
```

CUDA unavailable on CPU Pods is expected.

## SSH

Laptop-to-Pod SSH is separate from Pod-to-GitHub SSH. See `docs/ssh.md`. Update the laptop SSH alias when a Pod is recreated because its public endpoint may change. Never copy laptop private keys to Network Volume.

## Startup wrapper

`setup/runpod-start-wrapper.sh` is optional and only for images with a compatible `/start.sh`. Keep the Template's default command otherwise. Interactive shells still use `source /workspace/bootstrap.sh`.

## Docs

- `docs/ssh.md`: laptop-to-Pod and Pod-to-GitHub SSH.
- `docs/project-agent-policy.md`: Conda laptop / uv RunPod policy for project agents.
- `setup/install-uv-env.sh`: install uv and create persistent RunPod venv.
- `setup/bootstrap.sh`: sourceable shell bootstrap.
