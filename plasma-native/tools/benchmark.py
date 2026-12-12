"""Sequential, foreground callback and process-tree measurements. Run in plasma-native."""

import argparse
import json
import os
from pathlib import Path
import statistics
import subprocess
import time

import psutil

parser = argparse.ArgumentParser()
parser.add_argument("--electron", default="web/node_modules/.bin/electron")
parser.add_argument("--repeat", type=int, default=2)
parser.add_argument("--count", type=int, choices=[4, 8, 16], default=4)
parser.add_argument("--material", default="plasma")
parser.add_argument("--width", type=int, default=960)
parser.add_argument("--height", type=int, default=540)
parser.add_argument("--quality", type=float, default=2)
args = parser.parse_args()
out = Path("captures")
out.mkdir(exist_ok=True)
hosts = {
    "qt": ["build/plasma-capture", str(Path("build/qml").resolve()), "tests", str(out)],
    "electron": [
        args.electron,
        "web",
        "--user-data-dir=" + str(Path("build/electron-data").resolve()),
    ],
}


def measure(name, spec):
    env = dict(os.environ, PLASMA_BENCH=json.dumps(spec))
    env.pop("ELECTRON_RUN_AS_NODE", None)
    with (out / (name + ".log")).open("w+") as log:
        proc = subprocess.Popen(hosts[name], env=env, stdout=log, stderr=log)
        root = psutil.Process(proc.pid)
        start = time.monotonic()
        rss = []
        cpu = []
        try:
            while proc.poll() is None:
                if time.monotonic() - start > 45:
                    raise TimeoutError(name)
                try:
                    tree = [root, *root.children(recursive=True)]
                    if time.monotonic() - start > 3:
                        rss.append(sum(p.memory_info().rss for p in tree) / 1048576)
                        cpu.append(
                            (
                                time.monotonic(),
                                sum(sum(p.cpu_times()[:2]) for p in tree),
                            )
                        )
                except psutil.NoSuchProcess:
                    pass
                time.sleep(0.25)
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait(timeout=5)
        log.seek(0)
        data = log.read()
    if proc.returncode or "BENCH_DATA " not in data:
        raise RuntimeError(data[-1000:])
    row = json.loads(data.split("BENCH_DATA ")[-1].splitlines()[0])
    if any(row[k] != spec[k] for k in ("width", "height")):
        raise ValueError("Window size constrained by display")
    vals = sorted(row.pop("samples"))
    row.update(
        spec,
        engine=name,
        metric="animation_callback_interval_ms",
        samples=len(vals),
        mean=statistics.mean(vals),
        rssMiB=statistics.median(rss),
        cpuCores=(cpu[-1][1] - cpu[0][1]) / (cpu[-1][0] - cpu[0][0]),
    )
    for pct in (50, 95, 99):
        row["p" + str(pct)] = vals[int((len(vals) - 1) * pct / 100)]
    print("PLASMA_BENCH " + json.dumps(row), flush=True)
    return row


for i in range(args.repeat):
    for scripted in [False, True]:
        spec = dict(
            material=args.material,
            width=args.width,
            height=args.height,
            quality=args.quality,
            count=args.count,
            scripted=scripted,
            maxPixels=2600000,
            mood="tidal",
            frost=0,
            tintOpacity=0,
        )
        a, b = [
            measure(name, spec)
            for name in (list(hosts) if i % 2 == 0 else list(reversed(hosts)))
        ]
        if a["effect"] != b["effect"] or a["dpr"] != b["dpr"]:
            raise ValueError("Mismatched effect resolution")
