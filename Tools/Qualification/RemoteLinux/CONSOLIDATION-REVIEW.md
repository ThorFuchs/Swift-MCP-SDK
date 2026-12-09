# Consolidated Linux launcher — review candidate

Status: PREPARED_NOT_RUN for native SDK execution. The original Codespaces
launcher and current diagnostic run remain on their separate branch. This
candidate preserves the transferred inactive hosted proposal in its parent.

Both execution entry points now share the same exact SDK/lock checks,
SwiftPM graph plus workspace-state identities, actual clean checkout checks,
sampled 4 GiB guard, finite per-stage execution, isolated child environment,
and named diagnostic/exit receipts. The Linux subreaper/pidfd helper rejects
missing kernel support, treats surviving descendants as a failure even after
leader exit 0, and separately records whether owned descendants joined.
No arbitrary process termination or filesystem cleanup is performed.

Review checks executed in the assistant's Linux analysis container:
- Python syntax of the new helper and its test file passed.
- Five synthetic workspace-state checks passed.
- Ownership test setup failed because this kernel does not expose
  /proc/self/task/<pid>/children. No ownership test pass is claimed.

Before using the successor for qualification, run the full helper tests in the
actual Codespaces or hosted environment, verify real workspace-state schema
and exact graph results, and inspect its signal/cleanup receipts.
Run from the RemoteLinux directory:
    python3 -m unittest -v test_qualification_support

The hosted adapter requires verified Swift 6.4.2 to be present already. It does
not install the toolchain; the signed archive bootstrap from the original
proposal remains in history, unqualified. The 10 GiB hosted entry floor is
separate from the 16 GiB Codespaces entry floor; neither changes the 4 GiB
continuous sampled guard. Real capacity remains to be demonstrated.
Hosted logs and receipt custody must be reviewed before activation; no workflow
was installed, triggered, or approved. No SDK production source, dependency
version, protocol referee, or existing admission changes are included.

## Codespaces support-control execution — 2026-12-08

Operator-provided terminal output records the exact helper and test sources
retrieved with `git show` at commit `9ce9e21778fbb8febcb069e6f583f8fcfa8674a9`.
The recorded helper and test blob identities are respectively
`21ae112630b5e62d041b0c65a3f556742c32d3fb` and
`a9a38549c9956447f57bb80834e533711f71ee5f`.
All eleven named tests in `python3 -B -m unittest -v test_qualification_support`
passed in 0.364 seconds in the observed x86_64 Ubuntu 24.04.5 Codespace.
Six ownership and five synthetic workspace-state controls passed, including
the orphan-in-new-session, disk-floor, timeout and nonzero-exit cases.
The earlier analysis-container kernel limitation remains historical evidence.
The operator transcript is reported execution evidence; no independent raw-log
archive or replay was obtained here. This closes the missing support-control
execution on that environment, subject to scoped review. The SDK diagnostic,
actual resolved 27-pin graph audit, hosted toolchain provisioning, other
architectures, security, dependency and RC1 admission remain distinct.
