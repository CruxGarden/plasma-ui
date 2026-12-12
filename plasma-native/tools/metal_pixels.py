"""Compare both complete Qt outputs with identical, frozen stress frames."""

import json
import os
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image
from stress import scenes, hosts

out = Path("build/metal-frames")
out.mkdir(exist_ok=True)
results = {}
cases = [(name, "plasma") for name in scenes]
cases += [
    ("1080p", mat) for mat in ["crystal", "metal", "mercury", "wood", "stone", "cloud"]
]
for name, mat in cases:
    key = name + "-" + mat
    width, height, count, frost = scenes[name]
    spec = dict(
        width=width,
        height=height,
        material=mat,
        count=count,
        frost=0.65 if frost else 0,
        tintOpacity=0.23 if frost else 0,
        blur=8 if frost else 0,
        passes=50 if frost else (36 if mat in ["crystal", "metal"] else 24),
        warm=16,
        samples=1,
        batch=16,
    )
    images = []
    for exe in ["plasma-stress", "plasma-metal"]:
        filename = out / f"{key}-{exe}.png"
        env = dict(
            os.environ, PLASMA_BENCH=json.dumps(spec), PLASMA_FRAME=str(filename)
        )
        process = subprocess.run(
            ["build/" + exe, *hosts["qt"][1:]],
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=45,
        )
        if process.returncode:
            raise RuntimeError(process.stdout[-1000:])
        with Image.open(filename) as im:
            if im.size != (width * 2, height * 2):
                raise ValueError("Unexpected target size")
            images.append(np.asarray(im.convert("RGB"), dtype=np.int16))
    if min(im.std() for im in images) < 1:
        raise ValueError("Empty frame")
    delta = np.abs(images[0] - images[1])
    row = dict(
        mean=round(float(delta.mean()), 8),
        p99=float(np.percentile(delta, 99)),
        max=int(delta.max()),
        aboveOne=int(np.count_nonzero(delta > 1)),
    )
    print(key, row, flush=True)
    results[key] = row
(out / "pixels.json").write_text(json.dumps(results, indent=2) + "\n")
failures = [
    key
    for key, row in results.items()
    if row["mean"] > 0.1 or row["p99"] > 1 or row["max"] > 10
]
if failures:
    raise SystemExit("Pixel regression: " + ", ".join(failures))
