# Plasma performance on Apple M3 Pro

**Qt used 37–51% less CPU time at 60 updates per second on this Mac. Electron finished queued frames faster.** With both engines rendering the same moving surfaces, Qt OpenGL took 8–19% longer per frame than Electron WebGL2 through ANGLE Metal across seven queued workloads. This result applies to the current rendering paths on the 18-GPU-core M3 Pro. A different Qt backend, driver or integrated GPU could change the ranking.

## What matters for hardware support

For the 16-surface scene with frost, tint and blur, moving from 1080p to 720p cut average time per frame by 59% in Qt and 58% in Electron. The same effects stayed enabled. Switching from Qt to Electron at 1080p saved about 8%. The resolution comparison uses proportionally scaled test layouts. It does not establish acceptable visual quality for a scaled production UI.

Budget the field separately from text, input, media, preview content and window composition. At 60 Hz the entire app has 16.67 ms per frame. At 120 Hz it has 8.33 ms. Test the lowest supported integrated GPU and an ordinary laptop with the same captures, live controls and representative application content before choosing minimum hardware. Use the existing quality setting to vary the field resolution independently of text. Require measurements of displayed frames and interaction latency before choosing a host for speed.

![Comparison of mean time per frame for four matched workloads](evidence/stress.png)

## Equal-work stress tests, December 11, 2026

Each pair is **Qt / Electron**. Times are milliseconds. The batched result averages batches of 16 frames, each ending with a synchronous 1×1 pixel read. CPU is summed user plus system time in the host process tree per frame for those runs. The last columns use a separate experiment with one blocking read after every frame. That includes synchronization and readback costs. The p95 is the nearest-rank 95th percentile across both single-frame runs.

| Effect resolution | Moving surfaces | Batched ms/frame | CPU ms/frame | Single mean | Single p95 |
| --- | --- | ---: | ---: | ---: | ---: |
| 1280 × 720 | 4 | 1.12 / 1.00 | 0.69 / 0.61 | 1.62 / 1.63 | 2.46 / 2.40 |
| 1920 × 1080 | 4 | 2.60 / 2.30 | 0.95 / 0.72 | 3.28 / 2.96 | 4.13 / 3.80 |
| 2136 × 1212 | 4 | 3.47 / 3.08 | 1.03 / 0.82 | 4.15 / 3.57 | 4.99 / 4.40 |
| 960 × 540 | 16 | 0.97 / 0.82 | 0.92 / 0.69 | 1.59 / 1.39 | 2.09 / 2.00 |
| 1920 × 1080 | 16 | 3.29 / 2.97 | 1.21 / 0.90 | 4.08 / 3.56 | 5.15 / 4.40 |
| 1280 × 720 | 16 + frost, tint, blur | 1.94 / 1.80 | 1.49 / 1.24 | 2.62 / 2.38 | 3.25 / 2.90 |
| 1920 × 1080 | 16 + frost, tint, blur | 4.71 / 4.34 | 1.90 / 1.46 | 5.36 / 5.02 | 6.20 / 5.90 |

The stress tests run without display pacing. Qt Quick renders the compiled plugin through QQuickRenderControl into an offscreen OpenGL target, including the final Qt composition. A hidden Electron window renders through the unmodified production React bundle. It reads the WebGL canvas before Chromium's window compositor. Host overhead, API differences, extra blits and readbacks all contribute. These figures measure the cost of producing frames in these harnesses. They do not isolate shader time or measure displayed FPS.

The same synthetic clock advances by 16 ms per frame, with identical rounded positions, geometry, material, 16-slot budget and 2× device scale. Each run warms up for 48 frames. Ordinary scenes use 24 passes. The heavier ones use 50 with frost 0.65, tint opacity 0.23 and background blur 8. Both hosts check dimensions and pass counts. The runner compares nine RGBA probes at the end of each paired run. They matched exactly across all 34 pairs. The separate 25-scene regression suite checks full frames. The reference has a hard 2.6-million-pixel limit. The largest matched buffer here is 2136 × 1212, just under the limit.

## Matched submission rate

Both engines submitted 60 updates per second on average in all three scenes. Qt used less process-tree CPU time at this rate. The renderer work was scheduled by a native timer in Qt and a JavaScript timer in Electron. Both flushed after each update and read back one pixel every second. Scheduling, driver and browser overhead are part of the result. This is a synthetic rate test, with no measurement of vsync or presentation deadlines.

| Effect resolution | Moving surfaces | CPU ms/frame, Qt / Electron | Qt CPU saving | Median device GPU load, Qt / Electron |
| --- | --- | ---: | ---: | ---: |
| 1920 × 1080 | 4 | 1.48 / 3.03 | 51% | 37% / 46% |
| 1920 × 1080 | 16 + frost, tint, blur | 2.22 / 3.74 | 41% | 45% / 47% |
| 1280 × 720 | 16 + frost, tint, blur | 2.28 / 3.62 | 37% | 33% / 39% |

At 1080p with 16 surfaces and all three effects, the saving of 1.52 CPU ms per update at 60 updates per second amounts to about 9% of one logical core. CPU time adds up work across processes and can overlap GPU execution. It cannot be subtracted directly from elapsed frame time.

The GPU percentages are whole-device readings and varied with background work. In the unrestricted 1080p tests the median was 97–99% for both engines. The evidence does not support a large reduction in GPU requirements. The clearest CPU benefit appeared when pacing submissions, while the unrestricted batched tests used more CPU per frame in Qt.

## Reproduce the stress tests

Follow the [build instructions](README.md) for the Qt Release build, Electron bundle and Python environment. Run from plasma-native on a 2× display with reduced motion off. Other scale factors fail explicitly to prevent mixed pixel counts. Each command runs two trials in opposite host order. Output files contain measured batch times, device names, CPU estimates, GPU samples and pixel probes. The two throughput commands use 512 and 240 measured frames per run. The paced command submits 300 frames and waits for completion once every 60 frames.

```sh
python3 tools/stress.py --frames 512 --out build/batch.jsonl
python3 tools/stress.py --frames 240 --batch 1 --out build/single.jsonl
python3 tools/stress.py --rate 60 --frames 300 --batch 60 --scenes 1080p 1080p-16-frost 720p-16-frost --out build/paced.jsonl
```

Evidence for [queued work](evidence/batch.jsonl), [synchronous frames](evidence/single.jsonl) and [paced submissions](evidence/paced.jsonl) is recorded separately. CPU is sampled at host log markers and checked against elapsed time. It excludes WindowServer and unrelated apps. GPU load is sampled externally from the macOS IOAccelerator device counter roughly every 100 ms. The counter includes other applications, can lag transitions and cannot attribute work to one process. Background activity and thermals were uncontrolled. Only the runs after the initial high background load subsided are included.

## Earlier windowed comparison

The Qt process used less resident memory in these runs. Electron delivered animation callbacks more frequently. The hosts ran at different callback rates, so these measurements cannot establish rendering speed, latency or energy efficiency.

### December 11, 2026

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

### Reproduce the windowed comparison

After the builds in the README, keep the window visible, leave reduced motion off for this fixture and run each pair on the same display.

```sh
python3 tools/benchmark.py --count 4 --repeat 2
python3 tools/benchmark.py --count 8 --repeat 1
python3 tools/benchmark.py --count 16 --repeat 1
```

The runner rejects different effect dimensions or device pixel ratios. Save stdout to retain the PLASMA_BENCH records. Additional flags include `--material`, `--width`, `--height`, `--quality` and `--electron`. The interactive demos also emit callback summaries via B. Use `python3 tools/compare.py qt.log web.log` for matching interactive settings.

## Before optimization

Capture actual presentation timestamps, per-pass GPU time, allocations, dedicated or shared GPU memory, power and input-to-display latency under representative Crux Garden content. Repeat across materials, quality levels, resolutions up to 4K and physical 60/120 Hz displays, including an RTX 5080 and entry-level hardware. Compare repeated runs at matched delivered frame rates. Investigate the callback pacing difference before attributing it to shaders. No optimization or production performance conclusion follows from this baseline. Require a measured bottleneck, a controlled before/after run and a new pixel comparison for any caching, pooling, tiling or backend change.
