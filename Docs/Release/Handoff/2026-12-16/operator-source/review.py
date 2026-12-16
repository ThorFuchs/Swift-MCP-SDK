#!/usr/bin/env python3
"""Independent-ish raw trace triage for D5; never upgrades RC1/security. No archived code executed."""
import argparse, collections, hashlib, json, pathlib, re, zipfile
def need(x,msg):
    if not x: raise ValueError(msg)
def sha(b):return hashlib.sha256(b).hexdigest()
DEF=["boundReadinessClosesAcceptedSubscriptionChannelsAndListener","tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen"]
CTL=["d5ControlledTLSCooperativePeer","d5ControlledTLSWithholdingPeer"]
def inspect(log):
    invocations={}
    for m in re.finditer(r"^D5_INVOCATION id=([\w-]+) tls=(true|false) peer=(curl|cooperate|withhold)$",log,re.M):
        need(m[1] not in invocations,"duplicate invocation")
        invocations[m[1]]={"tls":m[2]=="true","peer":m[3],"phases":[],"peer_phases":[]}
    for m in re.finditer(r"^D5_PHASE id=([\w-]+) seq=(\d+) ns=(\d+) mono_ns=(-?\d+) phase=(.*)$",log,re.M):
        need(m[1] in invocations,"orphan phase")
        invocations[m[1]]["phases"].append({"seq":int(m[2]),"ns":int(m[3]),"mono_ns":int(m[4]),"phase":m[5]})
    for m in re.finditer(r"^D5_PEER id=([\w-]+) mode=(cooperate|withhold) ns=(\d+) mono_ns=(\d+) phase=([\w.]+)$",log,re.M):
        need(m[1] in invocations and invocations[m[1]]["peer"]==m[2],"peer invocation mismatch")
        invocations[m[1]]["peer_phases"].append({"ns":int(m[3]),"mono_ns":int(m[4]),"phase":m[5]})
    for key,v in invocations.items():
        phases=v["phases"]; peer=v["peer_phases"]
        need([x["seq"] for x in phases]==list(range(len(phases))),"sequence gap")
        need([x["mono_ns"] for x in phases]==sorted(x["mono_ns"] for x in phases) and all(x["mono_ns"]>0 for x in phases),"server clock")
        need([x["mono_ns"] for x in peer]==sorted(x["mono_ns"] for x in peer),"peer clock")
        names=[x["phase"] for x in phases]; pn=[x["phase"] for x in peer]
        first=lambda prefix:next((x["mono_ns"] for x in phases if x["phase"].startswith(prefix)),None)
        app=first("channel.application.close.all"); sock=first("channel.socket.close.all"); child=first("registry.child.closeFuture.success")
        common=["registry.accepted.1","registry.observers.installed","subscription.acknowledged","service.shutdown.requested","registry.child.closeFuture.success"]
        errors=[]
        if any(names.count(x)!=1 for x in common):errors.append("missing/duplicate essential phase")
        if any(x in names for x in ("registry.invalid","registry.observers.failed")):errors.append("observer invalid")
        if not (app and sock and child and app<=sock<=child):errors.append("missing or inverted close-chain")
        if v["tls"] and "channel.application.tls.handshakeCompleted" not in names:errors.append("TLS event recognition not proven")
        if v["peer"]!="curl":
            required=["handshake.verified","subscription.acknowledged","server.close_notify.received","peer.close_notify."+("flushed" if v["peer"]=="cooperate" else "withheld")]
            if any(pn.count(s)!=1 for s in required):errors.append("controlled peer witness incomplete")
            if all(pn.count(s)==1 for s in required):
                times=[next(x["mono_ns"] for x in peer if x["phase"]==s) for s in required]
                if times!=sorted(times):errors.append("peer phase inversion")
                if not(app and child and app<=times[-2]<=times[-1]<=child):errors.append("peer/server alert ordering not established")
        v["coverage_gaps"]=errors
        v["tls_shutdown_completed_event"]=("channel.application.tls.shutdownCompleted" in names)
        v["application_to_socket_close_ms"]=(sock-app)/1e6 if app and sock else None
        v["socket_to_child_close_ms"]=(child-sock)/1e6 if sock and child else None
        v["service_deadline_reported"]="service.run.error=drainDeadline" in names
        v["timer_attribution"]="NOT_DIRECTLY_OBSERVED"
    return invocations
def review(path):
    with zipfile.ZipFile(path) as z:
        names=z.namelist();need(len(names)==len(set(names)),"duplicate members")
        need(all("/" not in n and "\\" not in n and n not in (".","..") for n in names),"unsafe members")
        need(z.testzip() is None,"CRC"); payload={n:z.read(n) for n in names}
    manifest=json.loads(payload["SHA256SUMS.json"]);need(set(manifest)==set(payload)-{"SHA256SUMS.json"},"manifest set")
    need(all(sha(payload[n])==h for n,h in manifest.items()),"manifest digest")
    s=json.loads(payload["summary.json"]);mode=s["mode"]; tests=[]
    need(mode in ("baseline","diagnostic"),"mode")
    need(s.get("rc1")==s.get("security")=="HOLD","status scope")
    for n in payload:
        stem=n[:-5]
        if n.endswith(".json") and stem+".stdout" in payload and stem+".stderr" in payload:
            r=json.loads(payload[n])
            need(r["stage"]==stem and r["stdout_sha256"]==sha(payload[stem+".stdout"]) and r["stderr_sha256"]==sha(payload[stem+".stderr"]),"process receipt integrity "+stem)
    if s["status"]=="DIAGNOSTIC_EXECUTED_REVIEW_REQUIRED":
        pre=json.loads(payload["preflight.json"]); before=json.loads(payload["products-before.json"]); after=json.loads(payload["products-after.json"])
        need(pre["source"]==s["source_after"],"source identity drift")
        exact={"baseline":("4cff2fd8ee77698cfe849ffea175470498bf59f2","3e346aae056d72285397608a084380fdb96f32f6"),"diagnostic":("5f0d765578cd1ff1887b7701bc24339beceedb3a","7a848c9049c59f371f500360ad5964b2101e5036")}[mode]
        need((pre["source"]["commit"],pre["source"]["tree"])==exact and pre["source"]["clean"],"candidate identity")
        need(before==after and len(before["elf_products"])==42,"ELF record drift")
        need(json.loads(payload["graph-before.checkouts.json"])==json.loads(payload["graph-after.checkouts.json"]) and len(json.loads(payload["graph-before.checkouts.json"]))==27,"checkout record drift")
        w1=json.loads(payload["graph-before.workspace.json"]); w2=json.loads(payload["graph-after.workspace.json"])
        for w in (w1,w2):w["object"]["dependencies"].sort(key=lambda row:row["packageRef"]["identity"])
        need(w1==w2,"workspace state drift")
    for n in sorted(payload):
        if not n.startswith("test-") or not n.endswith(".json"):continue
        r=json.loads(payload[n]);stem=n[:-5];need(r["stage"]==stem,"stage identity")
        for ext in ("stdout","stderr"):need(r[ext+"_sha256"]==sha(payload[stem+"."+ext]),"raw stream")
        log=payload[stem+".stdout"].decode();name=stem.split("-",2)[-1]
        starts=re.findall(r"^◇ Test (\w+)\([^)]*\) started\.$",log,re.M)
        pos=re.findall(r"^✔ Test (\w+)\([^)]*\)(?: with (\d+) test cases)? passed after [\d.]+ seconds?\.$",log,re.M)
        red=re.findall(r"^✘ Test (\w+)\([^)]*\) failed after .*",log,re.M)
        named_ok=starts==[name] and ((r["exit"]==0 and pos==[(name,"2" if name==DEF[0] else "")] and not red) or (r["exit"]==1 and red==[name] and not pos))
        inv=inspect(log); wanted=2 if name==DEF[0] else 1
        gaps=[]
        if not named_ok:gaps.append("named raw receipt incomplete")
        if mode=="diagnostic":
            if len(inv)!=wanted:gaps.append("missing invocation trace")
            expected=[(False,"curl"),(True,"curl")] if name==DEF[0] else [(True,"cooperate" if name==CTL[0] else "withhold" if name==CTL[1] else "curl")]
            if sorted((v["tls"],v["peer"]) for v in inv.values())!=sorted(expected):gaps.append("unexpected invocation roles")
            if name==DEF[1] and "D5_OVERLAP terminal=" not in log:gaps.append("background continuity witness missing")
        tests.append({"name":name,"exit":r["exit"],"stage_reason":r["reason"],"coverage_gaps":gaps,"invocations":inv})
    expected=DEF*3 if mode=="baseline" else DEF+CTL+DEF
    complete=([t["name"] for t in tests]==expected and s["status"]=="DIAGNOSTIC_EXECUTED_REVIEW_REQUIRED" and all(t["stage_reason"]=="completed" and not t["coverage_gaps"] and all(not v["coverage_gaps"] for v in t["invocations"].values()) for t in tests))
    return {"archive_sha256":sha(path.read_bytes()),"mode":mode,"status":"RAW_TRACE_REVIEW_REQUIRED" if complete else "HOLD_INCOMPLETE","rc1":"HOLD","security":"HOLD","tests":tests,"limitations":["No native timer callback was instrumented. Duration and missing shutdownCompleted are supporting evidence only.","Peer SSLObject receipts are direct controlled endpoint observations, not captured server alerts or vendor source trace.","Do not transfer source admission or mark original D4 RED as cleared."]}
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("archive",type=pathlib.Path);p.add_argument("--output",type=pathlib.Path,required=True);a=p.parse_args()
    a.output.write_text(json.dumps(review(a.archive),indent=2,sort_keys=True)+"\n")
