# SSH setup

There are two separate SSH directions. Do not confuse them.

## A. Laptop -> RunPod Pod

This connection is for opening a terminal on the Pod. RunPod injects the SSH public keys registered in the RunPod account into the Pod's authorized_keys when SSH is enabled. This is independent of the GitHub key stored under /workspace/.secrets.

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

For the RunPod proxy endpoint, the alias has this form (replace username with the exact command shown for the current Pod):

```sshconfig
Host phd-runpod
  HostName ssh.runpod.io
  User <POD_ID_AND_PROXY_SUFFIX>
  Port 22
  IdentityFile ~/.ssh/id_ed25519-runpod
  IdentitiesOnly yes
  ServerAliveInterval 30
  ServerAliveCountMax 3
```

To verify that the laptop key matches a key installed in the Pod, compare the output of `ssh-keygen -lf ~/.ssh/<laptop-key>.pub` on the laptop with `ssh-keygen -lf /root/.ssh/authorized_keys` on the Pod. Never copy the laptop private key to the volume.

For RunPod proxy SSH, use the exact `ssh <pod-id>-<suffix>@ssh.runpod.io` command displayed by RunPod instead; the proxy hostname and username differ from direct SSH. The direct host/port or proxy command can change when the Pod is recreated. Refresh this alias when needed.

On Windows, ensure the key is loaded in the Windows OpenSSH agent or use the appropriate absolute key path. Do not copy a private laptop key onto the Network Volume.

## B. RunPod Pod -> GitHub

This connection enables `git clone/pull` of private repos. It uses a dedicated GitHub SSH key kept at:

```text
/workspace/.secrets/ssh/phd_intrinsic_dimension
/workspace/.secrets/ssh/phd_intrinsic_dimension.pub
```

The private key is restored to ephemeral `$HOME/.ssh` by `source /workspace/bootstrap.sh`.

The public key must be registered as an SSH key on a GitHub account that has access to the private repository. A Deploy Key is a different, repository-scoped mechanism.

Test:

```bash
ssh -T git@github.com
git ls-remote git@github.com:amirhme2025/phd-intrinsic-dimension.git HEAD
```

If `git ls-remote` says repository not found/permission denied, verify that the key registered on GitHub is the exact public key printed by:

```bash
cat /workspace/.secrets/ssh/phd_intrinsic_dimension.pub
```

Do not reuse the laptop-to-Pod SSH key for Pod-to-GitHub unless there is a deliberate security reason.

## Security

- Never commit private keys, `.secrets`, tokens, or credential files.
- Use separate keys for laptop-to-Pod and Pod-to-GitHub.
- Restrict the Pod key to only the access it needs.
