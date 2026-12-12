#!/usr/bin/env python3
"""Read JSON lines prefixed PLASMA_BENCH from two saved application logs."""

import json, re, sys
from pathlib import Path

if len(sys.argv) != 3:
    raise SystemExit("usage: compare.py qt.log web.log")


def records(name):
    out = []
    for line in Path(name).read_text(errors="replace").splitlines():
        m = re.search(r"PLASMA_BENCH\s+(\{.*?\})", line)
        if m:
            try:
                out.append(json.loads(m.group(1)))
            except ValueError:
                continue
    return out


fields = (
    "count",
    "material",
    "width",
    "height",
    "quality",
    "maxPixels",
    "mood",
    "frost",
    "tintOpacity",
    "scripted",
    "dpr",
    "metric",
)
a, b = map(records, sys.argv[1:])
matches = 0
for x in a:
    for y in b:
        if any(k not in x or k not in y or x[k] != y[k] for k in fields):
            continue
        matches += 1
        print({k: x[k] for k in fields})
        print("metric       Qt       Electron")
        for k in ("samples", "mean", "p50", "p95", "p99"):
            print(f"{k:9} {x[k]:9.3f} {y[k]:9.3f}")
if not matches:
    raise SystemExit("No equivalent recorded scenarios. Match settings first.")
print(
    "Callback intervals are not actual presentation/GPU timings. Verify all other visual and runtime settings separately."
)
