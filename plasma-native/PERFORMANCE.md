# Local comparison on Apple M3 Pro

The Qt process used less resident memory in these runs. Electron delivered animation callbacks more frequently. The hosts ran at different callback rates, so these measurements cannot establish rendering speed, latency or energy efficiency.

## December 11, 2026

macOS 27.0.1 arm64, Qt 6.9.3 Release with desktop OpenGL, Electron 44.4.5 with Chromium WebGL2 on ANGLE Metal. Both renderers identified the Apple M3 Pro in the capture runs. The Electron host loaded the production bundle of the [pinned library](UPSTREAM.md). The Qt host imported the compiled plugin. Both used the same 960 × 540 logical window, DPR 2, quality 2 and 1920 × 1080 effect buffer. Plasma material, dark tidal field, default elevation, zero frost and tint opacity, 16-slot budget, pointer effects and entrance disabled. Fixed geometry still renders the animated field. Moving geometry adds 24-pixel horizontal sine offsets to the same layout.

Each cell shows **Qt / Electron**. Intervals are milliseconds. RSS is MiB. CPU is equivalent logical cores.

| Surfaces | Geometry | Mean interval | p95 interval | Median summed RSS | CPU |
| ---: | --- | ---: | ---: | ---: | ---: |
| 4 | Fixed | 16.05 / 8.33 | 17.48 / 9.15 | 115.41 / 398.02 | 0.23 / 0.43 |
| 4 | Moving | 16.15 / 8.33 | 21.16 / 9.15 | 115.57 / 402.08 | 0.21 / 0.41 |
| 8 | Fixed | 16.13 / 8.33 | 18.41 / 9.20 | 117.61 / 397.86 | 0.19 / 0.35 |
| 8 | Moving | 16.02 / 8.33 | 17.09 / 9.20 | 117.16 / 409.28 | 0.06 / 0.53 |
| 16 | Fixed | 16.13 / 8.33 | 18.84 / 9.20 | 117.41 / 405.14 | 0.23 / 0.41 |
| 16 | Moving | 16.05 / 8.33 | 17.46 / 9.10 | 115.00 / 418.06 | 0.25 / 0.42 |

[All 16 run summaries](evidence/bench.json) include effective resolution, sample counts, median and p99. Runs were sequential, two seconds warm-up and 15 seconds sampled. The four-surface result averages two runs of each host statistic, reversing launch order for the second pair. Eight and sixteen surfaces each have one run per condition. Background work and thermal state were uncontrolled. Treat the low CPU result for eight moving surfaces as provisional.

Qt measures FrameAnimation intervals and Chromium measures requestAnimationFrame timestamps. Neither verifies display presentation. The process sampler checks the host and descendants every 250 ms after three seconds from process launch. It sums resident pages, which can double-count shared memory. CPU uses the change in cumulative user and system time over elapsed time. The sample includes host runtime overhead. The [recordings](README.md) advance a scripted clock and have no timing value.

## Reproduce

After the builds in the README, keep the window visible, leave reduced motion off for this fixture and run each pair on the same display.

```sh
python3 tools/benchmark.py --count 4 --repeat 2
python3 tools/benchmark.py --count 8 --repeat 1
python3 tools/benchmark.py --count 16 --repeat 1
```

The runner rejects different effect dimensions or device pixel ratios. Save stdout to retain the PLASMA_BENCH records. Additional flags include `--material`, `--width`, `--height`, `--quality` and `--electron`. The interactive demos also emit callback summaries via B. Use `python3 tools/compare.py qt.log web.log` for matching interactive settings.

## Before optimization

Capture actual presentation timestamps, per-pass GPU time, allocations, dedicated or shared GPU memory, power and input-to-display latency under representative Crux Garden content. Repeat across materials, quality levels, resolutions up to 4K and physical 60/120 Hz displays, including an RTX 5080 and entry-level hardware. Compare repeated runs at matched delivered frame rates. Investigate the callback pacing difference before attributing it to shaders. No optimization or production performance conclusion follows from this baseline. Require a measured bottleneck, a controlled before/after run and a new pixel comparison for any caching, pooling, tiling or backend change.
