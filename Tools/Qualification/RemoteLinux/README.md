# RC1 Linux Codespaces — provisioning candidate

Status: PREPARED_NOT_RUN. This separate environment is for the public-source
diagnostic on immutable SDK commit `b4c8c29dcc6e45a0c5964a1a95205f65a7f0aa1e`.
It changes neither SDK source nor package resolution. No automated test,
post-create command, Actions workflow, additional repository permission request,
private evidence transfer or port exposure is configured.

The official Swift Noble image is pinned to the historical multi-architecture
index documented in the existing Linux hosted qualification proposal.
The Docker Hub tag can move; verify the pinned index and chosen platform
manifest are actually available. The added Ubuntu tools are installed using
the configured package repositories; their exact installed versions remain
runtime provenance to record. This environment is not security-admitted.
Use only public SDK inputs and synthetic loopback fixtures, and do not supply
user/repository secrets. Do not copy private qualification archives here.

The operator selects the available 4-core / 16-GiB / 32-GiB
`standardLinux32gb` machine. Actual free capacity and native architecture
are not inferred from that label. Provisioning is an explicitly user-started,
potentially billable operation; keep the idle timeout bounded and stop the
Codespace after use. This uses the Swift development image directly rather
than an additional nested Docker build.

In the Codespace, from the repository root:

```bash
uname -m
cat /etc/os-release
swift --version
/usr/bin/curl --version | head -n 1
python3 --version
id
df -h / /workspaces
git rev-parse HEAD
git status --short

git worktree add --detach /workspaces/rc1-diagnostic-source \
  b4c8c29dcc6e45a0c5964a1a95205f65a7f0aa1e

python3 Tools/Qualification/RemoteLinux/rc1_diagnostic.py \
  --sdk /workspaces/rc1-diagnostic-source \
  --run-dir /workspaces/rc1-linux-run-001 \
  --arch "$(uname -m)"
```

The launcher preflight must pass; it requires 16 GiB build-volume free
space and a 4 GiB guard. Record actual host/guest architecture, provisioned
image identity, installed tools and available space. This is not a native
ARM64 qualification merely because the image supports ARM64.

Only after the operator has reviewed the environment and authorized
the execution, repeat the launcher command with `--execute`.
Do not rerun or overwrite a failed run directory. Preserve all receipts.
The launcher has no network namespace isolation and does not by itself
establish a security admission. Verify inputs and execution boundaries
before using it; use controlled synthetic TLS fixtures. Raw receipts stay
in the designated run directory, outside Git, and must be reviewed before
transfer. Copy evidence to approved custody before Codespaces deletion.

Do not treat provisioning, compilation, or one diagnostic PASS as the
remaining platform, security, dependency or RC1 admission.
