#!/usr/bin/env python3
"""Read-only off-host replay; runs no archived Python or native SDK tests."""
import argparse, collections, copy, hashlib, json, pathlib, re, stat, subprocess, tempfile, zipfile

def require(cond, label):
    if not cond: raise ValueError(label)
def sha(b): return hashlib.sha256(b).hexdigest()
def decode(b): return json.loads(b)
def archive(path, prefix=""):
    with zipfile.ZipFile(path) as z:
        names=z.namelist()
        require(len(names)==len(set(names)), "duplicate ZIP members")
        for info in z.infolist():
            p=pathlib.PurePosixPath(info.filename)
            require(not p.is_absolute() and ".." not in p.parts and "\\" not in info.filename and not info.is_dir() and stat.S_IFMT(info.external_attr>>16) in (0,stat.S_IFREG), "unsafe member "+info.filename)
            require(info.filename.startswith(prefix), "unexpected prefix")
        require(z.testzip() is None,"CRC check")
        data={n[len(prefix):]:z.read(n) for n in names}
    manifest=decode(data["SHA256SUMS.json"])
    require(set(manifest)==set(data)-{"SHA256SUMS.json"}, "manifest inventory")
    for n,h in manifest.items(): require(sha(data[n])==h,"manifest digest "+n)
    return data

def git(repo,*args): return subprocess.check_output(["git","-C",str(repo),*args],stderr=subprocess.DEVNULL)
def graph(g,sdk,scratch):
    g=copy.deepcopy(g)
    def visit(n):
        p=n["path"]; identity=n["identity"]
        if p==sdk or p.startswith(sdk+"/"):
            require(n["url"]==p,"local url")
            n["path"]=n["url"]="$SDK"+p[len(sdk):]
            if p==sdk:
                require(identity==sdk.rsplit("/",1)[1],"local identity")
                n["identity"]="$SDK"
        else:
            require(p.rsplit("/",1)[0]==scratch+"/checkouts" and p.rsplit("/",1)[1].lower()==identity,"remote checkout path "+p)
            n["path"]="$CHECKOUT/"+identity
        n["traits"]=sorted(n["traits"])
        for c in n["dependencies"]: visit(c)
    visit(g)
    return g
def workspace(w,sdk):
    w=copy.deepcopy(w)
    rows=w["object"]["dependencies"]
    for row in rows:
        p=row["packageRef"]; q=row["state"]
        if p["kind"]=="fileSystem":
            name=sdk.rsplit("/",1)[1]
            require(p["identity"]==p["name"]==row["subpath"]==name and p["location"]==q["path"]==sdk,"local workspace")
            p["identity"]=p["name"]=row["subpath"]=p["location"]=q["path"]="$SDK"
    rows.sort(key=lambda r:r["packageRef"]["identity"])
    return w

def review(kitfile,returnfile):
    k=archive(kitfile,"CPW03-D4-R1/"); r=archive(returnfile)
    e=lambda n:r["evidence/"+n]
    J=lambda n:decode(e(n))
    for n,b in r.items():
        if n.startswith("contract/"): require(b==k[n[9:]],"contract differs "+n)
    for n in ("d3-review.json","d3-targeted-Return.zip"): require(e(n)==k[n],"D3 mismatch")
    spec=decode(k["source-spec.json"]); d=decode(k["discovery-contract.json"])["release"]; n=decode(k["native-contract.json"])
    p=J("preflight.json"); s=J("summary.json")
    commit=spec["candidate_commit"]; tree=spec["candidate_tree"]
    require(commit=="4cff2fd8ee77698cfe849ffea175470498bf59f2" and tree=="3e346aae056d72285397608a084380fdb96f32f6","source identity")
    for row in (p,s,decode(k["d3-review.json"])):
        require(row["candidate_commit"]==commit and row["candidate_tree"]==tree,"source receipt")
    require(p["d3_review"]==decode(k["d3-review.json"]) and p["d3_review_sha256"]==sha(k["d3-review.json"]),"preflight D3")
    require(p["configuration"]==s["configuration"]=="release" and p["expected_functions"]==d["functions"] and p["expected_cases"]==d["cases"],"mode and count")
    require(p["entry_free_bytes"]>=p["entry_guard_bytes"]==16*2**30 and p["live_guard_bytes"]==4*2**30,"entry guard")
    with tempfile.TemporaryDirectory() as tmp:
        bundle=pathlib.Path(tmp)/"candidate.bundle"; bundle.write_bytes(k["owner-source.bundle"])
        require(sha(bundle.read_bytes())==spec["bundle_sha256"],"bundle digest")
        repo=pathlib.Path(tmp)/"repo"
        subprocess.run(["git","-c","core.hooksPath=/dev/null","clone","-q","--no-checkout","--branch",spec["branch"],str(bundle),str(repo)],check=True)
        require(git(repo,"rev-parse","HEAD").decode().strip()==commit and git(repo,"rev-parse","HEAD^{tree}").decode().strip()==tree,"restored bundle")
        git(repo,"fsck","--strict","--no-reflogs")
        require(git(repo,"cat-file","commit",commit)==k["candidate-commit.object"],"commit bytes")
        require(git(repo,"ls-tree","-rz","--full-tree",commit)==k["candidate-tree.ls-tree"],"tree bytes")
        require(git(repo,"show",commit+":Package.resolved")==k["Package.resolved.reference"],"lock bytes")
        locks={}
        for pkg,sub in n["packages"].items():
            pins=decode(git(repo,"show",commit+":"+(sub+"/" if sub else "")+"Package.resolved"))["pins"]
            locks[pkg]={row["identity"]:row["state"] for row in pins}
    sdk="/workspaces/owner-r1-candidate"; run="/workspaces/rc1-cpw03-d4-r1-release-001"
    plan={}
    for pkg,sub in n["packages"].items():
        scratch=run+"/"+pkg+"-scratch"
        args=["--package-path",sdk+("/"+sub if sub else ""),"--scratch-path",scratch,"--cache-path",run+"/cache"]
        swift=lambda command,tail:["swift",command,*args,*tail]
        locked=["--disable-automatic-resolution"]; build=locked+["--jobs","2","-c","release"]
        plan[pkg+"-locked-resolve"]=swift("package",["--force-resolved-versions","resolve"])
        for phase in ("before","after"): plan[pkg+"-graph-"+phase]=swift("package",locked+["show-dependencies","--format","json"])
        if pkg=="root":
            opts=build+["-Xswiftc","-enable-testing"]
            plan["root-build-tests"]=swift("build",opts+["--build-tests"])
            plan["root-discovery"]=swift("test",opts+["list","--skip-build"])
            plan["root-full"]=swift("test",opts+["--no-parallel","--skip-build"])
        else:
            product=next(v[1] for v in n["fixtures"].values() if v[0]==pkg)
            plan[pkg+"-build"]=swift("build",build+["--product",product])
            plan[pkg+"-bin-path"]=swift("build",locked+["-c","release","--show-bin-path"])
    require(plan==p["plan"]==s["plan"] and set(plan)==set(s["steps"]),"exact command plan")
    for stage,cmd in plan.items():
        t=J(stage+".json")
        require(t["stage"]==stage and t["command"]==cmd and t["cleanup"]=="JOINED" and t["reason"]=="completed" and t["error_type"] is None,"receipt "+stage)
        require(t["exit"]==(1 if stage=="root-full" else 0) and t["minimum_sampled_free_bytes"]>=p["live_guard_bytes"],"exit or guard "+stage)
        for stream in ("stdout","stderr"): require(t[stream+"_sha256"]==sha(e(stage+"."+stream)),"stream "+stage)
        require(s["steps"][stage]==dict(t,receipt_sha256=sha(e(stage+".json"))),"summary receipt "+stage)
    audit={}
    for pkg,ref in n["graphs"].items():
        for phase in ("before","after"):
            stage=pkg+"-graph-"+phase
            g=decode(e(stage+".stdout")); w=J(stage+".workspace.json"); ch=J(stage+".checkouts.json")
            require(graph(g,sdk,run+"/"+pkg+"-scratch")==graph(ref["graph"],ref["sdk"],ref["scratch"]),"graph "+stage)
            require(workspace(w,sdk)==workspace(ref["workspace"],ref["sdk"]),"workspace "+stage)
            require(ch==n["checkouts"] and len(ch)==27,"checkout records "+stage)
            remote={row["packageRef"]["identity"]:row["state"]["checkoutState"] for row in w["object"]["dependencies"] if row["packageRef"]["kind"]=="remoteSourceControl"}
            require(remote==locks[pkg] and set(remote)==set(ch),"lock workspace "+stage)
            for identity,state in remote.items(): require(ch[identity]["clean"] and ch[identity]["revision"]==state["revision"],"checkout revision "+identity)
            require(s["graphs"][stage]["graph_sha256"]==sha(e(stage+".stdout")) and s["graphs"][stage]["workspace_sha256"]==sha(e(stage+".workspace.json")),"graph summary")
            audit[stage]=len(ch)
    paths=e("root-discovery.stdout").decode().splitlines(); require(len(paths)==len(set(paths))==877 and sorted(paths)==sorted(d["paths"]),"discovery inventory")
    byname={re.search(r"([A-Za-z_][A-Za-z_0-9]*)\([^)]*\)$",path).group(1):path for path in paths}
    require(len(byname)==877 and set(byname)==set(d["known_cases"]) and sum(d["known_cases"].values())==1126,"unique function case contract")
    raw=e("root-full.stdout").decode(); starts=collections.Counter(); positive={}; failures=[]; red=[]; runs=[]; active=None
    for line in raw.splitlines():
        if line=="◇ Test run started.": require(active is None,"nested test run"); active=[0,0]
        if m:=re.fullmatch(r"◇ Test (\w+)\([^)]*\) started\.",line):
            require(active is not None,"start outside run"); starts[m[1]]+=1; active[0]+=1
        if m:=re.fullmatch(r"✔ Test (\w+)\([^)]*\)(?: with (\d+) test cases)? passed after [\d.]+ seconds?\.",line):
            name=m[1]; cases=int(m[2] or 1)
            require(name not in positive and name in byname and cases==d["known_cases"][name] and starts[name]==1 and active is not None,"positive "+name)
            positive[name]={"cases":cases,"line":line,"path":byname[name]}; active[1]+=1
        if m:=re.fullmatch(r"✘ Test (\w+)\([^)]*\) failed after .*",line): failures.append(m[1])
        if line.startswith("✘"): red.append(line)
        if m:=re.fullmatch(r"(✔|✘) Test run with (\d+) tests? in \d+ suites? (passed|failed) after .*",line):
            require(active is not None and active[0]==int(m[2]),"aggregate")
            require((m[3]=="passed")== (active[0]==active[1]),"aggregate result")
            runs.append({"started":active[0],"passed":active[1],"status":m[3],"line":line}); active=None
    fail="tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen"
    require(active is None and starts==collections.Counter({x:1 for x in byname}),"all functions started exactly once")
    require(set(positive)==set(byname)-{fail} and failures==[fail] and len(red)==4,"failure population")
    require(sum(v["cases"] for v in positive.values())==1125 and len(runs)==21 and sum(t["status"]=="passed" for t in runs)==20,"case and aggregate count")
    require("Caught error: .drainDeadline" in red[0],"raw failure")
    c=J("root-full.classification.json")
    require(c["positive"]==positive and c["negative_markers"]==red and c["missing_positive"]==[fail] and c["observed_positive_cases"]==1125 and not c["clean"],"classification agreement")
    before=J("products-before.json"); after=J("products-after.json")
    require(before==after and len(before["elf_products"])==42,"recorded ELF identities")
    polls={}
    for m in re.finditer(r"STDIO_H4_POLL_TIMEOUT cancel=(false|true) filled=(\d+) elapsed=([\d.]+) seconds requested_ms=(\d+)",raw):
        require(m[1] not in polls and int(m[2])>0 and 1<=float(m[3])<2 and m[4]=="1000","STDIO poll")
        polls[m[1]]={"filled":int(m[2]),"elapsed_s":float(m[3]),"requested_ms":int(m[4])}
    require(set(polls)=={"false","true"} and "STDIO_H4_CANCEL wake_observed=true" in raw,"STDIO wake")
    marker="OVERLAP_WITNESS background_https=active lifecycle_tls=starting"
    require(raw.count(marker)==1,"overlap marker")
    part=raw.split(marker,1)[1].split("✘ Test "+fail+"()",1)[0]
    phases={m[2]:float(m[1]) for m in re.finditer(r"LIFECYCLE_PHASE tls=true ([\d.]+) seconds ([^\n]+)",part)}
    names=["service.shutdown.requested","listener.closeFuture=success()","subscription.client.exit=0","component.forceClose","transport.owner.cancelled","child.closeFuture=success()","transport.run.joined","service.run.error=drainDeadline"]
    require(all(x in phases for x in names) and [phases[x] for x in names]==sorted(phases[x] for x in names),"phase chronology")
    origin=phases[names[0]]; relative={name:round((phases[name]-origin)*1000,6) for name in names}
    require(s["finalized"] and s["driver_exit"]==1 and s["rc1"]=="HOLD" and s["security"]=="HOLD","final status")
    return {"status":"RED_CONFIRMED","scope":"OFF_HOST_RELEASE_EVIDENCE_REVIEW", "rc1":"HOLD","security":"HOLD","candidate_commit":commit,"candidate_tree":tree,"inputs":{"kit":{"bytes":kitfile.stat().st_size,"sha256":sha(kitfile.read_bytes()),"manifest_records":len(k)-1},"native_return":{"bytes":returnfile.stat().st_size,"sha256":sha(returnfile.read_bytes()),"manifest_records":len(r)-1}},"source_bundle_restored":True,"receipts":{"total":len(plan),"exit_zero":len(plan)-1,"root_full_exit":1,"all_joined":True},"graphs":audit,"recorded_elf_identity_matches":42,"fixture_records":s["fixtures"],"test_inventory":{"functions":877,"expected_cases":1126,"positive_functions":len(positive),"positive_cases":sum(x["cases"] for x in positive.values()),"aggregate_runs":runs,"negative_markers":red},"direct_stdio_poll":polls,"overlap_phase_ms_from_shutdown":relative,"listener_to_child_close_ms":round((phases[names[5]]-phases[names[1]])*1000,6),"client_to_child_close_ms":round((phases[names[5]]-phases[names[2]])*1000,6),"storage":{"entry_free_bytes":p["entry_free_bytes"],"final_free_bytes":s["free_bytes"],"next_heavy_entry_floor_bytes":p["entry_guard_bytes"],"live_floor_bytes":p["live_guard_bytes"]},"limits":["Native execution not repeated; physical runner logs are archived claims.","No native ELF bytes present for independent off-host hashing.","D4 Debug return absent; Release does not exercise Debug-only witnesses.","No TLS alert/timer trace in Release; causal hypothesis not proven."]}
if __name__=="__main__":
    ap=argparse.ArgumentParser(); ap.add_argument("kit",type=pathlib.Path); ap.add_argument("native_return",type=pathlib.Path); ap.add_argument("--output",type=pathlib.Path,required=True); a=ap.parse_args()
    out=review(a.kit,a.native_return)
    a.output.write_text(json.dumps(out,indent=2,sort_keys=True)+"\n")
    print(out["status"],out["candidate_commit"],sha(a.output.read_bytes()))
