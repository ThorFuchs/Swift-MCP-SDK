#!/usr/bin/env python3
"""Synthetic stdlib TLS peer control; not SDK / NIOSSL evidence."""
import argparse, pathlib, socket, ssl, subprocess, sys, tempfile, threading, time, uuid
p=argparse.ArgumentParser();p.add_argument("cert",type=pathlib.Path);p.add_argument("key",type=pathlib.Path); a=p.parse_args()
ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);ctx.load_cert_chain(a.cert,a.key)
for mode in ("cooperate","withhold"):
    with socket.socket() as listener,tempfile.TemporaryDirectory() as td:
        listener.bind(("127.0.0.1",0));listener.listen(1);listener.settimeout(4)
        result=[]
        def server():
            try:
                raw,_=listener.accept();raw.settimeout(3)
                with ctx.wrap_socket(raw,server_side=True) as ss:
                    request=ss.recv(16384)
                    assert b"POST /mcp HTTP/1.1" in request
                    ss.sendall(b"HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\n\r\nnotifications/subscriptions/acknowledged\n")
                    ss.settimeout(.75)
                    try:
                        handle=ss.unwrap();handle.close();result.append("clean")
                    except TimeoutError:
                        result.append("timeout")
            except Exception as e:result.append(type(e).__name__)
        thread=threading.Thread(target=server);thread.start()
        folder=pathlib.Path(td);(folder/"input").write_bytes(b"{}")
        proc=subprocess.run([sys.executable,"-B",str(pathlib.Path(__file__).with_name("controlled_peer.py")),"--port",str(listener.getsockname()[1]),"--ca",str(a.cert),"--input",str(folder/"input"),"--output",str(folder/"out"),"--trace",str(folder/"trace"),"--mode",mode,"--id",str(uuid.uuid4())],timeout=10)
        thread.join(timeout=5);assert not thread.is_alive()
        lines=(folder/"trace").read_text()
        assert proc.returncode==0,(mode,proc.returncode,lines)
        assert result==(["clean"] if mode=="cooperate" else ["timeout"]),(mode,result,lines)
        assert f"phase=peer.close_notify.{'flushed' if mode=='cooperate' else 'withheld'}" in lines
        assert "phase=socket.eof.after_alert" in lines
        print(f"PASS_SYNTHETIC_PEER_CONTROL {mode} server={result[0]}")
