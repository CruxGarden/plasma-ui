# Feature verification

**Local result, December 11, 2026.** The Release build and installed Crux.Plasma plugin run on the Apple M3 Pro. A clean second build reproduced the same frame statistics. Broader release qualification remains open.

## Metal comparison

The separate test executable runs the stress layouts through Qt Quick and direct Metal. [All 13 paired frames](evidence/metal-pixels.json) stayed within one RGB level of the OpenGL reference, including all seven materials. Mercury samples optional blur textures even in a scene without frost. Clear these textures before the first frame. The Metal benchmark has no interactive controls, live sources or deployment target. See the [three-host comparison](PERFORMANCE.md) for its scope.

## Matched frames

[Scene definitions](tests/scenes.json) drive [Qt](tests/Scene.qml) and [React in Electron](web/capture.jsx) with the same boxes, clock steps, settings, motion and pulses. The native test captures the window and checks the expected pass count. The reference reads the actual WebGL canvas in the render task, flattening transparency over the same window color. [The comparison](tools/pixels.py) converts tagged images to sRGB, checks dimensions and rejects flat captures. All 25 scenes rendered at 1280 × 720 physical pixels on a 2× display. Each frame contains 2,764,800 RGB channel samples.

The 99th percentile absolute channel difference was zero for every scene. The worst per-scene mean was 0.0001237 on the 0–255 scale. Three samples in Mercury differed by more than one level, with a maximum of seven. Every other scene stayed within one. The local regression guard fails for a mean above 0.1, a p99 above 1 or a maximum above 10. See [all results](evidence/pixels.json). These are field comparisons with no text. Native font rendering, full control appearance, raw alpha and arbitrary future frames remain outside this pixel test.

| Qt OpenGL | Electron WebGL2 |
| --- | --- |
| ![Qt Mercury](evidence/qt-mercury.png) | ![Electron Mercury](evidence/web-mercury.png) |

## Coverage

The parent verification passed 57 tests and its build, type and documentation checks. All six upstream Playwright tests passed. Native CTest passed all five suites. The installed copy passed control and GPU tests again. Test references below point to [math](tests/tst_math.qml), [motion](tests/qml/tst_motion.qml), [controls](tests/qml/tst_controls.qml), [graphics](tests/graphics/tst_field.qml) and [capture](tests/capture.cpp).

| Area | Local evidence | Remaining validation or deliberate boundary |
| --- | --- | --- |
| Seven materials | Captured plasma, crystal, metal, mercury, wood, stone and cloud against the original generator. | Other drivers and displays. |
| Background, mask, MRT, blur, height, composite | The renderer uses full-resolution RGBA8 background and composite, half-resolution RGBA16F intermediate targets and a final blit to Qt. The capture suite checks 18 base passes, 6 more each for tint and frost/elevation filtering, 12 for blurred inputs on crystal, metal or frost, and 8 for background blur. | Counts exclude Qt presentation and the final blit. An independent GPU trace remains open. |
| Optics and material parameters | optics, disabled, brushed, blur-limit, opaque, shine, mirror and matte exercise extremes and combinations including anisotropy, roughness, edge, thickness and tension. | Selected combinations, no claim of exhaustive continuous sweeps. |
| Fusion, solo, corners, culling | Each scene includes flush neighbors and a solo surface. Motion tests cover join sides, disabling fusion, culling and reentry. | Arbitrary transforms and complex clipping remain outside the fixture. |
| Moods and palette | Custom shorthand and six-digit colors, theme overrides, three presets and a sampled transition. | Check OS palette changes interactively. |
| Magnetic and grid snap | Upstream JS executes under QML. Motion tests check group filtering, latching, push-out, bounds, inset and opt-out. | Verify mixed pointing devices on physical hardware. |
| Offset, spring, viscosity, stretch, flow and forms | Compare 300 positions per trajectory at 60 Hz, 120 Hz and 80 ms stalls to the upstream integrator. Motion tests cover form events, speeds, ghosts and bounded movement. moving, spread, still and offset check the field. | Live input cadence varies across hosts. |
| Dragging, keyboard, momentum | Mouse capture, simulated touch, hiding during a drag, a nested button, arrow movement, offset updates and velocity fixtures pass. | Real multitouch, rapid cancellation and pen hardware. |
| Pointer, lean, pulses and energy | Mouse and keyboard pulse origins, distance scheduling, energy, reduced motion and spread frame. | End-to-end pointer latency and hover trajectories. |
| Surface overrides | Radius, tint, tintOpacity, frost, elevation, group and fuse feed a shared provider. Mixed control surfaces and live updates are exercised. | Wider per-surface visual combinations. |
| Registration, events, padding | Motion tests check event order, unregister, ghosts, join state and reduced padding. | Exact timing of animated padding with complex content. |
| Source images | Local, data URI and loopback HTTP tests check orientation, cancellation, broken bytes and teardown. Solid and procedural frames compared. | Production HTTPS, unusual codecs and wide-gamut media. |
| Video and live items | Synthetic red and green QVideoFrames, clearing, changing a same-window item and sampling a live field. The canvas scene checks orientation against WebGL. | Video uses CPU conversion. Camera/decoder surfaces, long playback and GPU synchronization need further testing. |
| Clear overlay and canvas placement | overlay frame, explicit PlasmaCanvas, field-on-field test, cycle rejection and interactive overlay recording. | Presentation ordering across drivers. Sharing requires a common window. |
| Reduced motion | macOS preference hook and explicit override. Tests verify pulse suppression, immediate placement and form behavior. | Manual OS preference changes and other platform bindings. |
| Resolution and budget | DPR 2 capture, pixel cap resizing, 4/8/16-surface workloads, excessive uniform budget failure and recovery. | 4K, display switching, allocation profiling and entry-level limits. |
| Controls | Button size and origin, switch labels, slider steps, disabled controls, controlled updates, tabs, keyboard wrapping, nested accordions and focus exclusion. Qt accessibility roles, names and selection checked. | Real VoiceOver traversal, high contrast, focus appearance and exact typography. Native accessible roles replace DOM attributes and heading levels. |
| Unsupported backend | Software Quick tests exercise the same control and layout tree. An invalid GL budget intentionally logs a critical error in test_graph before restoration. | Qt fallback uses gradients, border and tint. It has no CSS backdrop blur or rendered material effects. |
| Freeze on scroll | Flickable flick, runway activation, settling, scroll offsets and offscreen reset. | Opt in through scrollView and freezeOnScroll. Physical coarse scrolling and mixed fixed content need testing. |
| Lifecycle | Hide, release scene graph resources, show, restore source, change budget and cycle through 20 provider creations, source swaps and disposals. | Forced driver context loss, sustained leak and memory-growth profiling. |
| Browser integration | Provider discovery, property bindings, native focus, signals, Loader and QML lifetimes replace hooks, DOM nodes and SSR. Parent SSR and type tests still pass. | No HTML serialization, arbitrary DOM props or React runtime in Qt. |
| Module and examples | Fresh CMake build, installed plugin, package discovery, media capture, reference build and local tests. | Hosted CI run, deployment bundle and third-party redistribution review. |

See the [performance report](PERFORMANCE.md) for workload and measurement limits. No production app migration, general-purpose arbitrary shapes or internal stacking changes are part of this experiment.
