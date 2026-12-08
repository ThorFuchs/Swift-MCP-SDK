#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Inactive hosted adapter. Provision an independently verified Swift 6.4.2 first.

The canonical diagnostic owns resolution, graph/workspace audit, disk guard,
process cleanup, test selection and receipts. No toolchain download or artifact
upload occurs here. The original signed-toolchain proposal is retained in history.
"""
import os
from pathlib import Path
import sys


def main():
    root = Path(os.environ["GITHUB_WORKSPACE"])
    run = Path(os.environ["RUNNER_TEMP"]) / "rc1-native-lnx01"
    arch = os.environ["RC1_EXPECTED_ARCH"]
    if arch not in ("aarch64", "x86_64"):
        raise SystemExit("unsupported expected architecture")
    launcher = root / "workflow-src/Tools/Qualification/RemoteLinux/rc1_diagnostic.py"
    if not launcher.is_file():
        raise SystemExit("canonical launcher missing")
    env = {"PATH": os.environ["PATH"], "HOME": os.environ["HOME"],
           "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8"}
    argv = [sys.executable, str(launcher), "--sdk", str(root / "sdk"),
            "--run-dir", str(run), "--arch", arch, "--entry-free-gib", "10",
            "--execute"]
    os.execve(sys.executable, argv, env)


if __name__ == "__main__":
    main()
