"""Compare complete physical frames in unscaled 8-bit RGB."""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageCms
from io import BytesIO

folder = Path(sys.argv[1] if len(sys.argv) > 1 else "captures")
spec = json.loads(
    (Path(__file__).resolve().parents[1] / "tests/scenes.json").read_text()
)
results = {}


def rgb(path):
    im = Image.open(path)
    if "icc_profile" in im.info:
        im = ImageCms.profileToProfile(
            im,
            BytesIO(im.info["icc_profile"]),
            ImageCms.createProfile("sRGB"),
            outputMode="RGB",
        )
    return np.asarray(im.convert("RGB"), dtype=np.int16)


for case in spec["cases"]:
    name = case.get("name", case["material"])
    qt, web = [rgb(folder / f"{host}-{name}.png") for host in ("qt", "web")]
    if qt.shape != web.shape or min(qt.std(), web.std()) < 1:
        raise ValueError(
            f"{name}: different sizes or blank frame, {qt.shape}, {web.shape}"
        )
    delta = np.abs(qt - web)
    results[name] = dict(
        mean=round(float(delta.mean()), 7),
        changedChannels=int(np.count_nonzero(delta)),
        aboveOne=int(np.count_nonzero(delta > 1)),
        p95=float(np.percentile(delta, 95)),
        p99=float(np.percentile(delta, 99)),
        max=int(delta.max()),
    )
    print(name, results[name])
(folder / "pixels.json").write_text(json.dumps(results, indent=2) + "\n")
# Local regression thresholds. Keep isolated driver rounding visible in the report.
failed = [
    name
    for name, row in results.items()
    if row["mean"] > 0.1 or row["p99"] > 1 or row["max"] > 10
]
if failed:
    raise SystemExit("Pixel regression in " + ", ".join(failed))
