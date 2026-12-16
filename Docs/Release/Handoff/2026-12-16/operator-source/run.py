#!/usr/bin/env python3
"""D5 native operator driver. Default report is read-only. No automatic cleanup or remote action."""
import argparse, hashlib, json, os, pathlib, platform, re, shutil, signal, subprocess, sys, time, zipfile

HERE=pathlib.Path(__file__).resolve().parent
BASE="4cff2fd8ee77698cfe849ffea175470498bf59f2"
BASE_TREE="3e346aae056d72285397608a084380fdb96f32f6"
CANDIDATE="5f0d765578cd1ff1887b7701bc24339beceedb3a"
CANDIDATE_TREE="7a848c9049c59f371f500360ad5964b2101e5036"
D4_SDK=pathlib.Path("/workspaces/owner-r1-candidate")
D4_ROOT=pathlib.Path("/workspaces/rc1-cpw03-d4-r1-release-001")
LIVE=4*2**30
ENTRY=16*2**30
NAMES=["boundReadinessClosesAcceptedSubscriptionChannelsAndListener","tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen"]
CONTROLS=["d5ControlledTLSCooperativePeer","d5ControlledTLSWithholdingPeer"]
def need(x,msg):
    if not x: raise RuntimeError(msg)
def digest(p):
    with p.open("rb") as f: return hashlib.file_digest(f,"sha256").hexdigest()
def save(p,obj):
    p.write_text(json.dumps(obj,indent=2,sort_keys=True)+"\n")
def read(name): return json.loads((HERE/name).read_text())
def command(args,timeout=60):
    return subprocess.check_output([str(x) for x in args],stderr=subprocess.STDOUT,timeout=timeout)
def git(repo,*args):
    return command(["git","-C",repo,*args]).decode().strip()
def source(root,mode):
    want=(BASE,BASE_TREE) if mode in ("baseline","report") else (CANDIDATE,CANDIDATE_TREE)
    actual=(git(root,"rev-parse","HEAD"),git(root,"rev-parse","HEAD^{tree}"))
    need(actual==want,"source identity mismatch: "+str(actual))
    need(not git(root,"status","--porcelain","--untracked-files=all"),"source dirty")
    need((root/"Package.resolved").read_bytes()==(HERE/"Package.resolved.reference").read_bytes(),"root lock drift")
    return {"commit":actual[0],"tree":actual[1],"clean":True}
def packet():
    m=read("SHA256SUMS.json")
    actual={x.name for x in HERE.iterdir() if x.is_file() and x.name!="SHA256SUMS.json"}
    need(set(m)==actual,"packet file inventory changed")
    for n,h in m.items():
        need(digest(HERE/n)==h,"packet hash mismatch "+n)
def capacity(paths):
    rows={}
    for path in paths:
        path=path.resolve()
        while not path.exists(): path=path.parent
        rows[str(path)]=shutil.disk_usage(path).free
    return rows
def checkouts(scratch):
    expected=read("root-graph-after.checkouts.json")
    ws=json.loads((scratch/"workspace-state.json").read_text())
    rows=ws["object"]["dependencies"]
    actual={}
    for row in rows:
        p=row["packageRef"]; identity=p["identity"]
        need(p["kind"]=="remoteSourceControl","unexpected dependency kind")
        path=scratch/"checkouts"/row["subpath"]
        need(path.parent==scratch/"checkouts" and path.resolve()==path and path.is_dir(),"checkout path invalid")
        state={"revision":git(path,"rev-parse","HEAD"),"tree":git(path,"rev-parse","HEAD^{tree}"),"clean":not git(path,"status","--porcelain","--untracked-files=all")}
        need(state==expected.get(identity),"checkout drift "+identity)
        need(row["state"]["checkoutState"]["revision"]==state["revision"],"workspace revision "+identity)
        actual[identity]=state
    need(actual==expected and len(actual)==27,"checkout inventory")
    # Root remote workspace rows are expected byte-semantically identical.
    ref=read("root-graph-after.workspace.json")
    sort=lambda w:sorted(w["object"]["dependencies"],key=lambda row:row["packageRef"]["identity"])
    ref["object"]["dependencies"]=sort(ref); ws["object"]["dependencies"]=sort(ws)
    need(ws==ref,"workspace state mismatch")
    return actual
def norm_graph(g,sdk,scratch):
    import copy
    g=copy.deepcopy(g)
    def walk(n):
        actual=n["path"]
        if actual==str(sdk):
            need(n["url"]==actual and n["identity"]==sdk.name,"local graph identity")
            n["path"]=n["url"]=n["identity"]="$SDK"
        else:
            p=pathlib.Path(actual)
            need(p.parent==scratch/"checkouts" and p.name.lower()==n["identity"],"remote graph location")
            n["path"]="$CHECKOUT/"+p.name
        n["traits"]=sorted(n["traits"])
        for child in n["dependencies"]: walk(child)
    walk(g);return g
def graph_audit(out,stage,sdk,scratch):
    graph=json.loads((out/(stage+".stdout")).read_text())
    expected=read("root-graph-after.stdout")
    need(norm_graph(graph,sdk,scratch)==norm_graph(expected,D4_SDK,D4_ROOT/"root-scratch"),"graph mismatch")
    save(out/(stage+".checkouts.json"),checkouts(scratch))
    shutil.copyfile(scratch/"workspace-state.json",out/(stage+".workspace.json"))
def elf_products(path):
    expected=read("products-after.json")["elf_products"]
    rows={}
    for name in sorted(expected):
        p=path/name
        need(p.is_file() and not p.is_symlink() and p.resolve()==p,"missing or noncanonical ELF "+name)
        with p.open("rb") as f: need(f.read(4)==b"\x7fELF","not ELF "+name)
        before=p.stat(); h=digest(p); after=p.stat()
        def info(s):return {"bytes":s.st_size,"device":s.st_dev,"inode":s.st_ino,"mtime_ns":s.st_mtime_ns}
        need(info(before)==info(after),"ELF changed while hashing")
        rows[name]=dict(info(after),sha256=h)
    need(len(rows)==42,"ELF count")
    return {"path":str(path),"elf_products":rows}
def preflight(a):
    packet()
    need(platform.system()=="Linux" and platform.machine()=="x86_64","Linux x86_64 only")
    sw=command(["swift","--version"]).decode().strip()
    need(sw==read("preflight.json")["swift"],"Swift version mismatch")
    curl=command(["/usr/bin/curl","--version"]).decode()
    need(curl==read("preflight.json")["curl"],"curl version mismatch")
    src=source(a.sdk,a.mode)
    paths=[a.sdk,a.scratch,a.cache,a.output]
    free=capacity(paths)
    need(min(free.values()) >= (ENTRY if a.mode=="diagnostic" else LIVE),"storage guard: "+str(free))
    meta={"source":src,"swift":sw,"curl":curl,"python":sys.version,"platform":platform.platform(),"free_bytes":free,"entry_guard_bytes":ENTRY,"live_guard_bytes":LIVE,"processes":command(["ps","-eo","pid,ppid,comm"]).decode(),"mode":a.mode}
    if a.mode!="diagnostic":
        need(a.sdk==D4_SDK and a.scratch==D4_ROOT/"root-scratch" and a.cache==D4_ROOT/"cache","baseline exact host paths required")
        product=pathlib.Path(read("products-after.json")["path"])
        observed=elf_products(product)
        need(observed==read("products-after.json"),"original D4 ELF identity mismatch; no reuse")
        meta["products_before"]=observed
        meta["checkouts_before"]=checkouts(a.scratch)
    else:
        need(a.sdk!=D4_SDK and not a.sdk.is_relative_to(D4_SDK) and not a.sdk.is_relative_to(D4_ROOT),"separate diagnostic source required")
        need(not a.scratch.exists() and not a.cache.exists(),"diagnostic scratch and cache must be fresh")
        need(not a.scratch.is_relative_to(a.sdk) and not a.cache.is_relative_to(a.sdk),"diagnostic scratch/cache must be outside source")
        need(a.scratch!=a.cache and not a.scratch.is_relative_to(a.cache) and not a.cache.is_relative_to(a.scratch),"scratch/cache overlap")
        need(not a.scratch.is_relative_to(D4_ROOT) and not a.cache.is_relative_to(D4_ROOT),"must not touch D4 artifacts")
    return meta
def stage(out,name,args,env,paths,limit):
    stdout=out/(name+".stdout"); stderr=out/(name+".stderr"); start=time.monotonic(); reason="completed"; minfree=min(capacity(paths).values())
    with stdout.open("xb") as so,stderr.open("xb") as se:
        proc=subprocess.Popen([str(x) for x in args],stdout=so,stderr=se,env=env,start_new_session=True)
        try:
            while proc.poll() is None:
                minfree=min(minfree,min(capacity(paths).values()))
                if minfree<LIVE: reason="live_storage_guard";break
                if time.monotonic()-start>limit: reason="timeout";break
                time.sleep(.2)
        except BaseException:
            reason="interrupted"
        finally:
            # Only the process group created by this invocation is touched.
            if proc.poll() is None:
                try: os.killpg(proc.pid,signal.SIGTERM)
                except ProcessLookupError: pass
                try: proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    try: os.killpg(proc.pid,signal.SIGKILL)
                    except ProcessLookupError: pass
                    proc.wait()
            # A completed leader may have orphaned child processes. If its
            # process group still exists, retain a HOLD and terminate it.
            try: os.killpg(proc.pid,0)
            except ProcessLookupError: pass
            else:
                reason="residual_process_group"
                try: os.killpg(proc.pid,signal.SIGTERM)
                except ProcessLookupError: pass
                time.sleep(1)
                try: os.killpg(proc.pid,signal.SIGKILL)
                except ProcessLookupError: pass
        exit_code=proc.wait()
    r={"stage":name,"argv":[str(x) for x in args],"exit":exit_code,"reason":reason,"elapsed_seconds":time.monotonic()-start,"minimum_sampled_free_bytes":minfree,"stdout_sha256":digest(stdout),"stderr_sha256":digest(stderr)}
    save(out/(name+".json"),r)
    need(reason=="completed" and minfree>=LIVE,"stage aborted "+name)
    return r
def pack(out):
    files=sorted(p for p in out.iterdir() if p.is_file() and p.name!="SHA256SUMS.json")
    save(out/"SHA256SUMS.json",{p.name:digest(p) for p in files})
    archive=out.with_name(out.name+"-Return.zip")
    with zipfile.ZipFile(archive,"x",compression=zipfile.ZIP_DEFLATED) as z:
        for p in sorted(out.iterdir()):z.write(p,p.name)
    print(json.dumps({"archive":str(archive),"bytes":archive.stat().st_size,"sha256":digest(archive)}))
def main():
    p=argparse.ArgumentParser()
    p.add_argument("--mode",choices=("report","baseline","diagnostic"),default="report")
    p.add_argument("--sdk",type=pathlib.Path,default=D4_SDK)
    p.add_argument("--scratch",type=pathlib.Path,default=D4_ROOT/"root-scratch")
    p.add_argument("--cache",type=pathlib.Path,default=D4_ROOT/"cache")
    p.add_argument("--output",type=pathlib.Path,required=True)
    p.add_argument("--authorize-native",action="store_true"); p.add_argument("--confirm-exclusive",action="store_true")
    p.add_argument("--authorize-heavy",action="store_true")
    a=p.parse_args()
    for name in ("sdk","scratch","cache","output"):setattr(a,name,getattr(a,name).expanduser().resolve())
    need(not a.output.exists() and not a.output.with_name(a.output.name+"-Return.zip").exists(),"fresh output required")
    need(not a.output.is_relative_to(a.sdk) and not a.output.is_relative_to(a.scratch) and not a.output.is_relative_to(a.cache) and not a.output.is_relative_to(D4_ROOT),"output outside source/build/D4")
    if a.mode=="report":
        print(json.dumps(preflight(a),indent=2,sort_keys=True));return 0
    need(a.authorize_native and a.confirm_exclusive,"operator native/exclusive approval required")
    need(a.mode!="diagnostic" or a.authorize_heavy,"explicit heavy-build approval required")
    a.output.mkdir(parents=False)
    summary={"mode":a.mode,"status":"HOLD","rc1":"HOLD","security":"HOLD","steps":[]}
    try:
        meta=preflight(a); save(a.output/"preflight.json",meta)
        env=os.environ.copy()
        env["CPW03_D5_PYTHON"]=str(pathlib.Path(sys.executable).resolve());env["CPW03_D5_PEER"]=str(HERE/"controlled_peer.py")
        # No proxy/TLS key logging changes; remove key logging for synthetic peer.
        env.pop("SSLKEYLOGFILE",None)
        args=["--package-path",a.sdk,"--scratch-path",a.scratch,"--cache-path",a.cache]
        locked=["--disable-automatic-resolution"]
        opts=locked+["--jobs","2","-c","release","-Xswiftc","-enable-testing"]
        if a.mode=="diagnostic": opts+=["-Xswiftc","-DCPW03_D5_TLS_DIAGNOSTIC"]
        def go(name,cmd,tail,timeout,allow_test_red=False):
            r=stage(a.output,name,["swift",cmd,*args,*tail],env,[a.sdk,a.scratch,a.cache,a.output],timeout)
            summary["steps"].append(r)
            source(a.sdk,a.mode)
            need(r["exit"] in ((0,1) if allow_test_red else (0,)),f"{name} exit {r['exit']}")
            return r
        if a.mode=="diagnostic":
            # Never touch D4 scratch. Resolve exact original pins and audit.
            go("locked-resolve","package",["--force-resolved-versions","resolve"],600)
        go("graph-before","package",locked+["show-dependencies","--format","json"],180)
        graph_audit(a.output,"graph-before",a.sdk,a.scratch)
        if a.mode=="diagnostic": go("build-tests","build",opts+["--build-tests"],2400)
        go("discovery","test",opts+["list","--skip-build"],120)
        paths=(a.output/"discovery.stdout").read_text().splitlines()
        for name in NAMES+(CONTROLS if a.mode=="diagnostic" else []):
            need(sum(("/"+name+"(") in line for line in paths)==1,"missing/duplicate selected discovery "+name)
        product=pathlib.Path(read("products-after.json")["path"]) if a.mode=="baseline" else a.scratch/"out"/"Products"/"Release-linux-x86_64"
        before=elf_products(product);save(a.output/"products-before.json",before)
        if a.mode=="baseline":need(before==read("products-after.json"),"D4 product drift before tests")
        # Fixed finite schedule. A prior RED is never overwritten by a later GREEN.
        names=(NAMES*3 if a.mode=="baseline" else NAMES+CONTROLS+NAMES)
        for i,name in enumerate(names,1):
            tag=f"test-{i:02d}-{name}"
            r=go(tag,"test",opts+["--no-parallel","--skip-build","--filter",name],120,True)
            log=(a.output/(tag+".stdout")).read_text(errors="strict")
            starts=re.findall(r"^◇ Test (\w+)\([^)]*\) started\.$",log,re.M)
            positives=re.findall(r"^✔ Test (\w+)\([^)]*\)(?: with (\d+) test cases)? passed after [\d.]+ seconds?\.$",log,re.M)
            reds=re.findall(r"^✘ Test (\w+)\([^)]*\) failed after .*",log,re.M)
            need(starts==[name],"selected named test not uniquely started: "+name)
            if r["exit"]==0:
                need(positives==[(name,"2" if name==NAMES[0] else "")] and not reds,"named positive receipt mismatch "+name)
            else: need(reds==[name] and not positives,"named RED receipt mismatch "+name)
        after=elf_products(product);save(a.output/"products-after.json",after);need(after==before,"ELF identity drift")
        go("graph-after","package",locked+["show-dependencies","--format","json"],180)
        graph_audit(a.output,"graph-after",a.sdk,a.scratch)
        summary["source_after"]=source(a.sdk,a.mode)
        summary["status"]="DIAGNOSTIC_EXECUTED_REVIEW_REQUIRED"
        summary["red_retained"]=any(s["exit"]!=0 for s in summary["steps"])
    except BaseException as e:summary["error"]=str(e)
    finally:
        summary["free_bytes_after"]=capacity([a.sdk,a.scratch,a.cache,a.output]);save(a.output/"summary.json",summary)
        pack(a.output)
    return 0 if summary["status"]=="DIAGNOSTIC_EXECUTED_REVIEW_REQUIRED" and not summary["red_retained"] else 1
if __name__=="__main__": raise SystemExit(main())
