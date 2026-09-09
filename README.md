# RunPod persistent-volume bootstrap (generic)

This kit restores git / GitHub CLI / SSH / conda onto a **new RunPod pod** whose
`$HOME` is ephemeral, while code and environments live on a **Network Volume**
mounted at `/workspace`.

It is **project-agnostic**. Put your own repositories under `/workspace/repos/`;
this kit does not assume any of them.

Suggested public GitHub name: **`runpod-workspace`** (clone it to
`/workspace/runpod-kit` so paths in the docs stay stable).

## Layout on the volume

```text
/workspace/
  runpod-kit/          ← this repository (scripts + docs)
  bootstrap.sh -> runpod-kit/setup/bootstrap.sh
  .secrets/            ← NOT in git (SSH keys, gh token, personal gitconfig)
  .local/bin/          ← NOT in git (gh binary, other volume tools)
  miniconda3/          ← NOT in git (conda + envs, e.g. myenv)
  repos/               ← your projects (each their own git remotes)
```

| Path | Persists across pods? | In this git repo? |
|------|------------------------|-------------------|
| `/workspace/runpod-kit` | yes (volume) | yes |
| `/workspace/.secrets` | yes | **never** |
| `/workspace/.local/bin` | yes | no (`setup/install-gh.sh`) |
| `/workspace/miniconda3` | yes | no |
| `/workspace/repos/*` | yes | no (separate remotes) |
| `$HOME` (`/root`) | **no** — wiped on a new pod | — |
| `tmux` / `screen` sessions | **no** — die when the pod is terminated | — |

There is no `/workspace/setup` or `/workspace/bin`. Scripts live in this repo;
the only convenience symlink at the volume root is `bootstrap.sh`.

## One-time setup (new machine / new volume)

1. Attach a Network Volume at `/workspace`.
2. Clone this kit:

   ```bash
   git clone https://github.com/<you>/runpod-workspace.git /workspace/runpod-kit
   ln -sfn /workspace/runpod-kit/setup/bootstrap.sh /workspace/bootstrap.sh
   ```

3. Create `/workspace/.secrets/` (see below). Copy `conf/gitconfig.example` to
   `.secrets/gitconfig` and fill in `user.name` / `user.email`.
4. Install Miniconda on the volume and create an env named `myenv` (override
   with `RUNPOD_CONDA_ENV`). Optional: `bash /workspace/runpod-kit/setup/install-gh.sh`
5. Optional Pod start command: `/workspace/runpod-kit/setup/runpod-start-wrapper.sh`

### Secrets (never commit)

```text
/workspace/.secrets/
  gitconfig            # identity + gh credential helper
  ssh/id_ed25519       # GitHub deploy/user key
  ssh/id_ed25519.pub
  ssh/config           # see conf/ssh-config.example
  ssh/known_hosts
  gh/hosts.yml         # from `gh auth login` + setup/save-gh-auth.sh
  gh/config.yml
  conda/home-conda/    # conda ToS / env registry; setup/save-conda-home.sh
```

After `gh auth login` on a pod:

```bash
bash /workspace/runpod-kit/setup/save-gh-auth.sh
```

## Every new pod

```bash
source /workspace/bootstrap.sh
```

Use **`source`**, not `bash`. `bash bootstrap.sh` restores files but cannot
change *your* terminal's `PATH`.

After that:

- New SSH terminals on the **same** pod load `~/.bashrc` → `myenv` on `PATH`
  (python/pip work). A full `conda activate` is **not** run by default because
  it takes ~30s on a Network Volume; set `RUNPOD_CONDA_ACTIVATE=1` if you need
  conda's shell hooks.
- **`tmux` / `screen` panes do the same.** You do **not** re-run bootstrap
  inside them. `~/.tmux.conf` / `~/.screenrc` start interactive bash so bashrc runs.
- CPU pod: edit, git, light Python. `torch.cuda.is_available()` is False; that
  is expected.
- GPU pod (any size): `bash /workspace/runpod-kit/setup/check-pod.sh --require-gpu`.
  That check also verifies the **live GPU architecture** against the torch wheel
  (Blackwell `sm_120` needs `cu128+`, not a `cu124` wheel).

```bash
bash /workspace/runpod-kit/setup/check-pod.sh
bash /workspace/runpod-kit/setup/check-pod.sh --require-gpu
bash /workspace/runpod-kit/setup/check-gpu.sh
```

If the GPU check fails with `no kernel image` / architecture mismatch:

```bash
bash /workspace/runpod-kit/setup/install-torch.sh
```

To redo restore on the current pod:

```bash
RUNPOD_KIT_FORCE=1 source /workspace/bootstrap.sh
```

## CPU vs GPU pods

The volume (code, `miniconda3`, secrets) is shared. Only the **machine** changes.

| You want | Deploy |
|----------|--------|
| Edit / git / debug CPU | CPU pod, same volume |
| Train / CUDA | GPU pod sized to the job, same volume |

PyTorch lives in `myenv` on the volume (one wheel, every pod). The current pin
is **`2.11.0+cu128`**: that build includes Ampere / Ada / Hopper **and**
Blackwell (`sm_120`). Changing GPU *model* inside that range does **not** need
a reinstall. What still matters:

- The **NVIDIA driver** on the pod (CUDA 12.8+ for this wheel; this is typical
  on current RunPod GPU images).
- A **new architecture** beyond the wheel (future `sm_13x`, or an old `cu124`
  wheel on Blackwell) → `check-pod.sh` fails; run `setup/install-torch.sh`.

A CPU pod simply has `cuda False`. Do not auto-install torch from bootstrap
(several GB on NFS).

Terminate vs stop: a **new** GPU size is a new pod. `tmux`/`screen` jobs do not
survive terminate. Keep the GPU pod alive until the run finishes; detach tmux
if you disconnect SSH.

## Scripts

| Script | Role |
|--------|------|
| `setup/bootstrap.sh` | `source /workspace/bootstrap.sh`: restore + env on `PATH` |
| `setup/post_start.sh` | copy secrets into `$HOME`, apt install tmux/screen |
| `setup/runpod-start-wrapper.sh` | optional container CMD |
| `setup/check-pod.sh` | CPU/GPU sanity, including GPU arch vs torch wheel |
| `setup/check-gpu.sh` | `check-pod.sh --require-gpu` |
| `setup/install-torch.sh` | (re)install the volume CUDA torch wheel (`cu128`) |
| `setup/save-gh-auth.sh` | persist `gh` login onto the volume |
| `setup/save-conda-home.sh` | persist `~/.conda` onto the volume |
| `setup/install-gh.sh` | download `gh` into `/workspace/.local/bin` |

## Environment variables

| Variable | Default | Meaning |
|----------|---------|---------|
| `WORKSPACE_ROOT` | `/workspace` | volume mount |
| `RUNPOD_CONDA_ENV` | `myenv` | conda env name under `miniconda3/envs/` |
| `RUNPOD_CONDA_ACTIVATE` | `0` | `1` = full `conda activate` (~30s on NFS). Default only prepends `myenv/bin` to `PATH`. |
| `RUNPOD_KIT_FORCE` | `0` | `1` = re-run restore even if this pod already did |
| `RUNPOD_TORCH_PREFIX` | `2.11.0+cu128` | expected `torch.__version__` prefix in `check-pod.sh` |

## Why `source` and why locale warnings

- Changing `PATH` / conda in the caller requires `source`. A child `bash script.sh`
  cannot update the parent shell.
- Official images often lack `en_US.UTF-8`. This kit sets `C.UTF-8` (always
  present, still UTF-8) so `perl`/`bash` stop warning.

## License

MIT. Keep `.secrets/` private.
