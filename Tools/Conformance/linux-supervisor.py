#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Linux outer ownership receipt for the existing official Node runner."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import signal
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "Tools/Qualification/RemoteLinux/qualification_support.py"
HELPER_BLOB = "21ae112630b5e62d041b0c65a3f556742c32d3fb"
ENTRY = 16 * 1024**3
GUARD = 4 * 1024**3


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(path):
    digest=hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda:stream.read(1024*1024),b""):
            digest.update(chunk)
    return digest.hexdigest()


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args],
                                   text=True, timeout=30).strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("all","server","client","extensions","smoke"))
    parser.add_argument("configuration", choices=("debug","release"), default="debug", nargs="?")
    parser.add_argument("--preflight", action="store_true")
    args = parser.parse_args()
    require(platform.system()=="Linux" and platform.machine() in ("x86_64","aarch64"),
            "native Linux x86_64 or aarch64 required")
    require(git("rev-parse","--show-toplevel")==str(ROOT), "unexpected source root")
    require(git("status","--porcelain","--untracked-files=normal")=="", "clean candidate required")
    data = HELPER.read_bytes()
    require(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()==HELPER_BLOB,
            "ownership helper identity mismatch")
    sys.path.insert(0,str(HELPER.parent))
    from qualification_support import enable_subreaper, execute_owned
    paths = [Path("/"),ROOT,ROOT/"Tools/Conformance/SwiftFixture"]
    def free():
        return min(shutil.disk_usage(p).free for p in paths)
    require(free()>=ENTRY, "16 GiB conformance entry capacity HOLD")
    node = shutil.which("node")
    require(node is not None, "Node not installed")
    require((ROOT/"Tools/Conformance/node_modules/.bin/conformance").is_file(),
            "install pinned referee explicitly first")
    receipt = {"schema":"conformance-linux-supervisor-v1","sdk":git("rev-parse","HEAD"),
               "tree":git("rev-parse","HEAD^{tree}"),"runner_sha256":sha(ROOT/"Tools/Conformance/run.mjs"),
               "root_lock_sha256":sha(ROOT/"Package.resolved"),
               "fixture_lock_sha256":sha(ROOT/"Tools/Conformance/SwiftFixture/Package.resolved"),
               "mode":args.mode,"configuration":args.configuration,
               "machine":platform.machine(),"helper_blob":HELPER_BLOB,
               "entry_free_bytes":free(),"entry_floor_bytes":ENTRY,"live_guard_bytes":GUARD,
               "network_isolated":False,"status":"READY_TO_ATTEMPT_NOT_QUALIFIED"}
    print(json.dumps(receipt,indent=2),flush=True)
    if args.preflight:
        return 0
    require(free()>=ENTRY, "entry capacity changed")
    os.umask(0o077)
    parent=ROOT/".build/conformance-supervisor"
    parent.mkdir(parents=True,exist_ok=True)
    out=Path(tempfile.mkdtemp(prefix=args.mode+"-"+args.configuration+"-",dir=parent))
    paths.append(out)
    (out/"home").mkdir(); (out/"tmp").mkdir()
    env={"PATH":os.environ["PATH"],"HOME":str(out/"home"),"TMPDIR":str(out/"tmp"),
         "LANG":"C.UTF-8","LC_ALL":"C.UTF-8","GIT_TERMINAL_PROMPT":"0",
         "GIT_CONFIG_GLOBAL":"/dev/null","GIT_CONFIG_NOSYSTEM":"1",
         "GIT_OPTIONAL_LOCKS":"0","MCP_CONFORMANCE_LINUX_SUPERVISOR":"1"}
    interrupted=False
    def note(_sig,_frame):
        nonlocal interrupted
        interrupted=True
    for sig in (signal.SIGINT,signal.SIGTERM,signal.SIGHUP):
        signal.signal(sig,note)
    enable_subreaper()
    os.chdir(ROOT)
    command=[node,str(ROOT/"Tools/Conformance/run.mjs"),args.mode,args.configuration]
    receipt["command"]=command
    # Overall host envelope only. No referee scenario or SDK timeout change.
    with (out/"runner.stdout").open("wb") as stdout,(out/"runner.stderr").open("wb") as stderr:
        execution=execute_owned(command,env=env,stdout=stdout,stderr=stderr,
                                free_bytes=free,minimum=GUARD,timeout=10800,
                                cancelled=lambda:interrupted)
    receipt.update(execution)
    receipt["stdout_sha256"]=sha(out/"runner.stdout")
    receipt["stderr_sha256"]=sha(out/"runner.stderr")
    intact=(git("rev-parse","HEAD")==receipt["sdk"] and
            git("rev-parse","HEAD^{tree}")==receipt["tree"] and
            sha(ROOT/"Package.resolved")==receipt["root_lock_sha256"] and
            sha(ROOT/"Tools/Conformance/SwiftFixture/Package.resolved")==receipt["fixture_lock_sha256"] and
            not git("status","--porcelain","--untracked-files=normal"))
    receipt["source_and_locks_unchanged"]=intact
    owned=(execution["cleanup"]=="JOINED" and execution["reason"]=="completed" and
           execution["error_type"] is None and not interrupted)
    receipt["status"]="RUNNER_EXIT_RETAINED_PENDING_REVIEW" if intact and owned else "HOLD"
    (out/"summary.json").write_text(json.dumps(receipt,indent=2)+"\n")
    print(json.dumps(receipt,indent=2),flush=True)
    print("Private outer receipt:",out,flush=True)
    # Preserve the actual referee orchestrator's exit; never convert HOLD to PASS.
    return execution["exit"] if owned and intact and execution["exit"] in (0,1) else 1


if __name__=="__main__":
    try:
        sys.exit(main())
    except (ValueError,RuntimeError,OSError,subprocess.SubprocessError) as error:
        print("HOLD:",type(error).__name__,str(error),file=sys.stderr)
        sys.exit(1)
