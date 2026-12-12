"""Equal-work renderer comparison. Run from plasma-native after the Release and reference builds."""

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import threading
import time

import psutil

hosts = {
    "qt": [
        "build/plasma-stress",
        str(Path("build/qml").resolve()),
        str(Path("tests/Stress.qml").resolve()),
    ],
    "electron": [
        "web/node_modules/.bin/electron",
        "web",
        "--user-data-dir=" + str(Path("build/electron-data").resolve()),
    ],
}
# Logical width, height, count, frost/tint/blur. The effect is 2x on both axes.
scenes = {
    "720p": (640, 360, 4, False),
    "1080p": (960, 540, 4, False),
    "1080p-16": (960, 540, 16, False),
    "1080p-16-frost": (960, 540, 16, True),
    "720p-16-frost": (640, 360, 16, True),
    "540p-16": (480, 270, 16, False),
    "cap": (1068, 606, 4, False),
}


def gpu():
    if sys.platform != "darwin":
        return None
    raw = subprocess.check_output(["ioreg", "-r", "-c", "IOAccelerator", "-l", "-w0"])
    values = re.findall(rb'"Device Utilization %"=(\d+)', raw)
    return int(values[0]) if len(values) == 1 else None


def cpu(root):
    return {
        p.pid: sum(p.cpu_times()[:2]) for p in [root, *root.children(recursive=True)]
    }


def run(host, spec):
    env = dict(os.environ, PLASMA_BENCH=json.dumps(spec))
    env.pop("ELECTRON_RUN_AS_NODE", None)
    time.sleep(0.4)
    idle = []
    for _ in range(3):
        time.sleep(0.1)
        idle.append(gpu())
    tracking = threading.Event()
    usage = []
    rss = []

    def monitor():
        while not tracking.wait(0.1):
            usage.append(gpu())
            if not tracking.is_set():
                try:
                    tree = [root, *root.children(recursive=True)]
                    rss.append(sum(p.memory_info().rss for p in tree) / 1048576)
                except psutil.NoSuchProcess:
                    pass

    log = []
    data = None
    with subprocess.Popen(
        hosts[host],
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    ) as child:
        root = psutil.Process(child.pid)
        watchdog = threading.Timer(65, child.kill)
        watchdog.start()
        try:
            for line in child.stdout:
                log.append(line[:400])
                if line.strip() == "START_SAMPLE":
                    start = cpu(root)
                    before = time.monotonic()
                    worker = threading.Thread(target=monitor, daemon=True)
                    worker.start()
                elif line.strip() == "END_SAMPLE":
                    elapsed = time.monotonic() - before
                    tracking.set()
                    stop = cpu(root)
                    worker.join()
                elif line.startswith("BENCH_DATA "):
                    data = json.loads(line.split(" ", 1)[1])
        finally:
            tracking.set()
            watchdog.cancel()
    if (
        child.returncode
        or not data
        or not data.get("gpu")
        or re.search("swiftshader|llvmpipe|software", data["gpu"], re.I)
    ):
        raise RuntimeError("".join(log)[-1800:])
    if start.keys() != stop.keys():
        raise RuntimeError("Process tree changed during sample")
    values = data.pop("samples")
    total = sum(values)
    if len(values) != spec["samples"] or abs(elapsed * 1000 - total) > max(
        40, total * 0.1
    ):
        raise RuntimeError(f"Timing markers disagree: {elapsed} s vs {total} ms")
    frames = spec["samples"] * spec["batch"]
    data.update(
        host=host,
        meanMs=total / frames,
        cpuMs=sum(stop[k] - start[k] for k in start) * 1000 / frames,
        wallSeconds=elapsed,
        gpuBefore=idle,
        gpuDuring=usage,
        processTreeRssMiB=rss,
        batchMs=[round(x, 4) for x in values],
    )
    return data


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--metal", action="store_true", help="Include the Qt Metal benchmark on macOS"
    )
    parser.add_argument("--repeat", type=int, default=2)
    parser.add_argument(
        "--rate",
        type=int,
        choices=[0, 60, 120],
        default=0,
        help="Pace submissions. Zero runs flat out.",
    )
    parser.add_argument("--batch", type=int, default=16)
    parser.add_argument("--frames", type=int, default=320)
    parser.add_argument("--scenes", nargs="+", choices=scenes, default=list(scenes))
    parser.add_argument("--out", default="build/stress.jsonl")
    args = parser.parse_args()
    if args.metal:
        if not Path("build/plasma-metal").is_file():
            parser.error("Build plasma-metal with Qt Shader Baker on macOS first")
        hosts["metal"] = ["build/plasma-metal", *hosts["qt"][1:]]
    if args.batch < 1 or args.frames < 1 or args.frames % args.batch or args.repeat < 1:
        parser.error("Use positive counts and complete batches")
    with open(args.out, "w") as output:
        for trial in range(args.repeat):
            for name in args.scenes:
                w, h, count, frost = scenes[name]
                spec = dict(
                    width=w,
                    height=h,
                    count=count,
                    material="plasma",
                    frost=0.65 if frost else 0,
                    tintOpacity=0.23 if frost else 0,
                    blur=8 if frost else 0,
                    passes=50 if frost else 24,
                    batch=args.batch,
                    rate=args.rate,
                    warm=48,
                    samples=args.frames // args.batch,
                )
                rows = {}
                order = list(hosts)
                offset = trial % len(order)
                order = order[offset:] + order[:offset]
                for host in order:
                    row = rows[host] = run(host, spec)
                    print(
                        name,
                        trial,
                        host,
                        "ms/frame %.3f CPU %.3f" % (row["meanMs"], row["cpuMs"]),
                        "GPU",
                        row["gpuBefore"],
                        row["gpuDuring"][:8],
                        flush=True,
                    )
                a = rows["qt"]["pixels"]
                delta = max(
                    abs(x - y)
                    for host in order
                    for u, v in zip(a, rows[host]["pixels"], strict=True)
                    for x, y in zip(u, v, strict=True)
                )
                if delta > 10 or len(a) != 9 or len(set(map(tuple, a))) < 2:
                    raise RuntimeError(
                        f"{name} final probes invalid, maximum error {delta}"
                    )
                print(
                    json.dumps(
                        dict(
                            scene=name,
                            trial=trial,
                            spec=spec,
                            maxProbeDelta=delta,
                            **rows,
                        ),
                        separators=(",", ":"),
                    ),
                    file=output,
                    flush=True,
                )


if __name__ == "__main__":
    main()
