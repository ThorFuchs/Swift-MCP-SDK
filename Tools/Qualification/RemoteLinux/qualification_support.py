# SPDX-License-Identifier: Apache-2.0
"""Linux-only process ownership and exact SwiftPM workspace-state checks.

Use in a dedicated supervisor process with no unrelated child processes.
"""
import ctypes
import os
from pathlib import Path
import signal
import subprocess
import time


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def children():
    return [int(x) for x in Path(f"/proc/self/task/{os.getpid()}/children").read_text().split()]


def enable_subreaper():
    require(not children(), "supervisor already has children")
    require(hasattr(os, "pidfd_open") and hasattr(signal, "pidfd_send_signal"),
            "Linux pidfd support required")
    libc = ctypes.CDLL(None, use_errno=True)
    if libc.prctl(36, 1, 0, 0, 0) != 0:  # PR_SET_CHILD_SUBREAPER
        raise OSError(ctypes.get_errno(), "PR_SET_CHILD_SUBREAPER")


def reap_adopted():
    # Call only after Popen has collected its leader's status.
    while True:
        try:
            if os.waitpid(-1, os.WNOHANG)[0] == 0:
                return False
        except ChildProcessError:
            return True


def signal_child(pid, sig):
    try:
        fd = os.pidfd_open(pid, 0)
        try:
            if pid in children():
                signal.pidfd_send_signal(fd, sig)
        finally:
            os.close(fd)
    except ProcessLookupError:
        pass


def join_owned(proc, grace=10, hard=20):
    """Stop only direct or adopted children; fail closed if they do not join."""
    start = time.monotonic()
    while True:
        if proc.poll() is not None and reap_adopted():
            return
        pids = children()
        elapsed = time.monotonic() - start
        require(elapsed < hard, "owned descendants did not join")
        sig = signal.SIGTERM if elapsed < grace else signal.SIGKILL
        for pid in pids:
            signal_child(pid, sig)
        time.sleep(0.05)


def execute_owned(command, *, env, stdout, stderr, free_bytes, minimum,
                  timeout, cancelled, interval=1, grace=10, hard=20):
    """Return the real leader exit and a separate guard/cleanup disposition."""
    require(not children(), "unexpected child before command")
    start = time.monotonic()
    low = free_bytes()
    reason = "completed"
    cleanup = "NOT_STARTED"
    error_type = None
    proc = None
    try:
        if cancelled():
            reason = "interrupted"
        elif low < minimum:
            reason = "disk_guard"
        else:
            proc = subprocess.Popen(command, env=env, stdout=stdout, stderr=stderr,
                                    start_new_session=True)
            while proc.poll() is None:
                low = min(low, free_bytes())
                if cancelled():
                    reason = "interrupted"
                    break
                if low < minimum:
                    reason = "disk_guard"
                    break
                if time.monotonic() - start >= timeout:
                    reason = "timeout"
                    break
                time.sleep(interval)
            if proc.poll() is not None:
                if not reap_adopted() and reason == "completed":
                    reason = "descendants_outlived"
    except BaseException as error:
        reason = "interrupted" if isinstance(error, KeyboardInterrupt) else "supervisor_error"
        error_type = type(error).__name__
    finally:
        if proc is not None:
            try:
                join_owned(proc, grace=grace, hard=hard)
                cleanup = "JOINED"
            except BaseException as error:
                cleanup = "NOT_JOINED"
                error_type = type(error).__name__
        try:
            low = min(low, free_bytes())
            if reason == "completed" and cancelled():
                reason = "interrupted"
            if reason == "completed" and low < minimum:
                reason = "disk_guard"
        except Exception as error:
            if reason == "completed":
                reason = "supervisor_error"
                error_type = type(error).__name__
    return {"exit": proc.returncode if proc is not None else None,
            "reason": reason, "cleanup": cleanup, "error_type": error_type,
            "minimum_sampled_free_bytes": low, "seconds": time.monotonic() - start}


def workspace_checkouts(expected, state, root):
    """Map the locked source/version/revision identities to actual checkout paths."""
    root = root.resolve(strict=True)
    rows = state["object"]["dependencies"]
    deps = {d["packageRef"]["identity"]: d for d in rows}
    require(len(rows) == len(deps) == len(expected) and deps.keys() == expected.keys(),
            "workspace dependency inventory mismatch")
    actual = {}
    for identity, pin in expected.items():
        dep = deps[identity]
        ref = dep["packageRef"]
        checkout_state = dep["state"]["checkoutState"]
        require(ref["kind"] == pin["kind"] == "remoteSourceControl"
                and ref["location"] == pin["location"], "workspace source mismatch: " + identity)
        require(checkout_state["revision"] == pin["state"]["revision"]
                and checkout_state["version"] == pin["state"]["version"],
                "workspace version/revision mismatch: " + identity)
        sub = Path(dep["subpath"])
        require(not sub.is_absolute() and len(sub.parts) == 1 and sub.name not in ("", ".", ".."),
                "invalid checkout subpath")
        path = root / sub
        require(path.is_dir() and not path.is_symlink() and path.resolve() == path,
                "invalid checkout directory")
        actual[identity] = path
    entries = {p for p in root.iterdir() if p.is_dir()}
    require(len(set(actual.values())) == len(expected) and entries == set(actual.values()),
            "checkout directory inventory mismatch")
    return actual
