# SSH setup

There are two separate SSH directions. Do not confuse them.

## A. Laptop -> RunPod Pod

This connection is for opening a terminal on the Pod. It uses the laptop's SSH key and the Pod endpoint shown in RunPod.

On the laptop, add a host alias to `~/.ssh/config` (replace the values with the current Pod details from RunPod):

```sshconfig
Host phd-runpod
  HostName <POD_PUBLIC_IP_OR_SSH_HOST>
  Port <POD_PUBLIC_PORT>
  User root
  IdentityFile ~/.ssh/<YOUR_LAPTOP_PRIVATE_KEY>
  IdentitiesOnly yes
  ServerAliveInterval 30
  ServerAliveCountMax 3
```

Then:

```bash
ssh phd-runpod
```

For RunPod proxy SSH, use the exact `ssh <pod-id>-<suffix>@ssh.runpod.io` command displayed by RunPod instead; the proxy hostname and username differ from direct SSH. The direct host/port or proxy command can change when the Pod is recreated. Refresh this alias when needed.

On Windows, ensure the key is loaded in the Windows OpenSSH agent or use the appropriate absolute key path. Do not copy a private laptop key onto the Network Volume.

## B. RunPod Pod -> GitHub

This connection enables `git clone/pull` of private repos. It uses a dedicated GitHub SSH key kept at:

```text
/workspace/.secrets/ssh/phd_intrinsic_dimension
/workspace/.secrets/ssh/phd_intrinsic_dimension.pub
```

The private key is restored to ephemeral `$HOME/.ssh` by `source /workspace/bootstrap.sh`.

The public key must be registered either:
- as a **Deploy Key** on the private `amirhme2025/phd-intrinsic-dimension` repository (read-only is sufficient for pull), or
- as an SSH key on the GitHub account that has access to that private repository.

Test:

```bash
ssh -T git@github.com
git ls-remote git@github.com:amirhme2025/phd-intrinsic-dimension.git HEAD
```

If `git ls-remote` says repository not found/permission denied, verify that the key registered on GitHub is the exact public key printed by:

```bash
cat /workspace/.secrets/ssh/phd_intrinsic_dimension.pub
```

A key added to the GitHub account's SSH keys is not the same thing as a Deploy Key, and a Deploy Key is repository-scoped.

## Security

- Never commit private keys, `.secrets`, tokens, or credential files.
- Use separate keys for laptop-to-Pod and Pod-to-GitHub.
- Restrict the Pod key to only the access it needs.
