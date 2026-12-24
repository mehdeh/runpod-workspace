# RunPod persistent workspace bootstrap

A project-agnostic kit for RunPod Pods that share a persistent Network Volume mounted at `/workspace`.

The laptop remains the development/source-of-truth machine. Project code is pushed to GitHub from the laptop and pulled on RunPod. Checkpoints, selected datasets, Python environments and experiment outputs may live on the Network Volume.

## Runtime model

This kit supports two distinct environments:

- **Laptop:** Conda (for example, environment `myenv`). Do not modify or replace the laptop Conda workflow.
- **RunPod:** `uv` + venv on the Network Volume. The venv is shared by CPU/GPU Pods attached to that same volume.
- **PyTorch/CUDA:** inherited from a compatible RunPod PyTorch template. The project venv is created with `--system-site-packages` so it can see the template's PyTorch install without reinstalling multi-GB CUDA wheels.

The shared venv approach is intentionally simple and keeps code and packages on Network Volume. If filesystem latency becomes a bottleneck, revisit local Pod staging later; do not add automatic copy/staging now.

## Suggested volume layout

```text
/workspace/
  runpod-kit/                  # this repository
  bootstrap.sh -> runpod-kit/setup/bootstrap.sh
  .secrets/                    # private; never commit
    ssh/...
  tools/                       # uv, optional gh
  venvs/phd-id/                # uv-managed RunPod environment
  repos/phd-intrinsic-dimension/
  datasets/
  checkpoints/
  artifacts/
  logs/
```

`$HOME` and the Pod container disk are ephemeral. A Network Volume persists across Pod stop/terminate; the Python environment and project artifacts under it persist too.

## One-time setup on a new Network Volume

1. Create/attach a Network Volume at `/workspace`.
2. Clone this kit to `/workspace/runpod-kit`.
3. Create the private `/workspace/.secrets` directory and provision SSH keys as described in `docs/ssh.md`.
4. Install uv and create the RunPod environment:

   ```bash
   bash /workspace/runpod-kit/setup/install-uv-env.sh
   ```

5. Add the project repo (private repositories require an SSH key or authenticated HTTPS):

   ```bash
   git clone git@github.com:amirhme2025/phd-intrinsic-dimension.git /workspace/repos/phd-intrinsic-dimension
   ```

6. Link `/workspace/bootstrap.sh` to `/workspace/runpod-kit/setup/bootstrap.sh`.

## Every new Pod / shell

Use the wrapper as a Pod start command only when the selected image has a compatible `/start.sh`. Otherwise keep the Template's default command and run:

```bash
source /workspace/bootstrap.sh
```

Use `source`, not `bash`, when you want PATH and venv activation to affect the current terminal.

The bootstrap:
- restores SSH identity/configuration from `/workspace/.secrets` into ephemeral `$HOME/.ssh`;
- sets PATH to the persistent tools and venv;
- activates the RunPod uv environment;
- does not install packages or replace PyTorch automatically.

The project repository should be updated with `git pull --ff-only` after laptop changes have been pushed.

## PyTorch Template and CUDA compatibility

Choose a PyTorch Template before creating a GPU Pod. The template defines the PyTorch wheel and CUDA runtime. GPU hosts also have a driver/CUDA compatibility constraint. Do not assume that every template works with every GPU.

Recommended current baseline for this workspace is a template with **PyTorch 2.8.0 + CUDA 12.8 (cu128)** when the selected GPU host supports it. A newer GPU architecture may require a newer wheel/template. Before a costly run:

1. Inspect the selected Pod's actual `torch.__version__`, `torch.version.cuda`, and `nvidia-smi`.
2. Run `bash /workspace/runpod-kit/setup/check-pod.sh --require-gpu`.
3. Do a tiny CUDA tensor/matmul test before the actual job.

Do not install a different Torch wheel into the shared uv venv to repair a mismatch: Torch belongs to the Pod Template. Select a suitable Template/GPU combination instead. The check script must never upgrade/downgrade Torch automatically.

## Cost and lifecycle policy for agents/operators

- Select the **cheapest available** CPU Pod that satisfies the requested CPU/RAM/storage requirements.
- Select the **cheapest available GPU** that satisfies required VRAM, compute capability, driver/CUDA and runtime requirements.
- Escalate to a stronger GPU only when measured memory/runtime requirements justify it; among suitable options, choose the lower price.
- Compare current availability and price for the intended Pod product and data center at creation time. Do not rely on a stale hard-coded GPU price.
- RunPod compute is billable while a Pod is running. After the requested commands/tests finish and outputs are safely written to Network Volume, **stop the Pod** unless the user explicitly asks to leave it running.
- Do not terminate a Pod that has un-synced output or a running job.
- Before stopping, check process/job state and confirm output paths on Network Volume.
- Do not start multiple GPU Pods for convenience. Start extra Pods only when explicitly requested and useful; stop them after tests.

## CPU and GPU checks

```bash
source /workspace/bootstrap.sh
bash /workspace/runpod-kit/setup/check-pod.sh
bash /workspace/runpod-kit/setup/check-pod.sh --require-gpu
```

On CPU Pods, `torch.cuda.is_available() == False` is expected. A CPU Pod can prepare the environment and run lightweight CPU tests; it cannot validate CUDA kernels.

## SSH

Laptop-to-Pod SSH is separate from Pod-to-GitHub SSH. Configure the laptop's `~/.ssh/config` with the current Pod's SSH endpoint from RunPod UI/API. See `docs/ssh.md`.

A Pod's public TCP host/port can change when the Pod is recreated. Update the laptop alias when this happens. Never commit private keys or RunPod access credentials.

## RunPod start wrapper

`setup/runpod-start-wrapper.sh` is optional and should be used only for official RunPod images whose default startup script is `/start.sh`. It calls `post_start.sh` and then hands off to `/start.sh`. It is not a replacement for `source /workspace/bootstrap.sh` in an interactive shell; the latter activates the venv in the current shell.

## Documentation

- `docs/ssh.md`: laptop-to-Pod SSH and Pod-to-GitHub SSH.
- `docs/project-agent-policy.md`: instructions to place in project `AGENTS.md` so coding agents know the laptop Conda / RunPod uv split.
- `setup/install-uv-env.sh`: installs uv-managed environment to the Network Volume.
- `setup/bootstrap.sh`: sourceable shell bootstrap.
