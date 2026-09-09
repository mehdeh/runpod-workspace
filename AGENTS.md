# AGENTS.md — runpod-kit (generic)

Project-agnostic RunPod Network Volume bootstrap. User projects live under
`/workspace/repos/` and are **not** this repository.

When this kit is cloned as `/workspace/runpod-kit` (with `bootstrap.sh` symlink
at `/workspace`), follow `/workspace/AGENTS.md` if it exists — that file is the
**this-volume** operator guide. This file is only about the kit itself.

## Do

- Restore a new pod with `source /workspace/bootstrap.sh` (not `bash`).
- Treat `$HOME` as ephemeral; persist credentials in `/workspace/.secrets/`.
- Never commit `/workspace/.secrets`, `/workspace/.local/bin/gh`, or `miniconda3`.
- Detect GPU with `nvidia-smi` on **this** pod. Do not assume a GPU model.
- After a GPU pod is up, run `check-pod.sh --require-gpu`. A `cu124` wheel
  cannot run Blackwell (`sm_120`); the fix is `setup/install-torch.sh` (`cu128`).
- CPU pod: CUDA false is success, not a broken env.
- Long jobs: `tmux` or `screen` **on the pod**. Sessions die if the pod is
  terminated (new GPU size = new pod).
- `tmux`/`screen` panes source `~/.bashrc`; do not re-run bootstrap inside them
  unless conda is missing.

## Do not

- Put project-specific experiment logic in this kit.
- `pip install torch` from a random project or PyPI default index (that can
  pull a CPU or `cu124` wheel). Use `setup/install-torch.sh` when the GPU arch
  check fails.
- Use Ferdowsi / other old hosts unless the volume `AGENTS.md` says so.
