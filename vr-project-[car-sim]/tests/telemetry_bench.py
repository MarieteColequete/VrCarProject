"""Linux release-tool trial. Pass the Kerygma checkout as the first argument."""
import json, os, subprocess as sp, sys, tempfile, time
from pathlib import Path
root = Path(sys.argv[1]).resolve()
game = Path(__file__).resolve().parents[1]
bin_dir = root / "target/release"
def trial(name, hz, clients, obs):
    with tempfile.TemporaryDirectory() as runtime:
        env = dict(os.environ, XDG_DATA_HOME=runtime, XDG_RUNTIME_DIR=runtime, TELEMETRY_HZ=str(hz))
        children = []
        def start(args, **kw):
            p=sp.Popen(args,env=env,cwd=game,stderr=sp.DEVNULL,**kw)
            children.append(p)
            return p
        try:
            p=start(["godot","--headless","--xr-mode","off","-s","res://tests/telemetry_bench.gd"],stdout=sp.PIPE,text=True)
            for line in p.stdout:
                if line.startswith("BENCH READY"):
                    break
            else:
                raise RuntimeError("Godot did not start")
            if obs:
                start([bin_dir/"kerygma-obs","run","--port","8794","--profile",root/"code/suite/kerobs/profiles/driving.toml"],stdout=sp.DEVNULL)
            if clients:
                start([bin_dir/"kerux","load","org.vrcarproject.game","--channel","vehicle.speed","--consumers",str(clients),"--size","0","--rate","30","--for","10"],stdout=sp.DEVNULL)
            def sample():
                path=Path(f"/proc/{p.pid}")
                ticks=(path/"stat").read_text().split()
                return time.monotonic(),sum(map(int,ticks[13:15]))/os.sysconf("SC_CLK_TCK"),int((path/"statm").read_text().split()[1])*os.sysconf("SC_PAGE_SIZE")/1048576
            time.sleep(2)
            samples=[sample()]
            for _ in range(9):
                time.sleep(.5)
                samples.append(sample())
            out=p.communicate(timeout=10)[0]
            record=json.loads(out.split("BENCH DATA ")[1].splitlines()[0])
            assert record["stats"].get("connected",0)==clients+int(obs), (name,record)
            record["cpu_percent_core"]=round(100*(samples[-1][1]-samples[0][1])/(samples[-1][0]-samples[0][0]),2)
            record["peak_rss_mib"]=round(max(x[2] for x in samples),2)
            print(name,json.dumps(record),flush=True)
        finally:
            for proc in children:
                if proc.poll() is None:proc.terminate()
                proc.wait()
for case in [("off",0,0,False),("idle",30,0,False),("kerux",30,1,False),("obs",30,0,True),("both",30,1,True),("sixteen",30,16,False),("max",60,1,True)]:
    trial(*case)
