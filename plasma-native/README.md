# Plasma Native

**Crux.Plasma 1.0** is an experimental Qt Quick module for the shared liquid surfaces in Plasma UI 0.8.0. It builds the original seven material shaders from the sibling React implementation. The module, three example windows and tests run independently of the Crux Garden desktop app.

[Desktop screenshots](evidence/desktop.png) · [Pearl panel](evidence/pearl.png)

Keep rendered videos local. To reproduce the gallery and playground recordings after building, run `python3 tools/preview.py` with `imageio-ffmpeg` installed. The script writes to the ignored `preview/` directory.

![Plasma, crystal, metal, mercury, wood, stone and cloud in the native gallery](evidence/materials.png)

The local release build passed the 25 matched rendering fixtures on an Apple M3 Pro. See [what is verified and what remains](PARITY.md), [measurements](PERFORMANCE.md) and the [source pin](UPSTREAM.md). This is a research build.

## Plasma in Crux Garden

**Plasma is the default Mood for Crux Garden.** The [Gyro logo](https://github.com/CruxGarden/crux-garden/tree/codex/gyro-native/apps/gyro/native#crux-garden-logo) and the panel below share a visual language. Keep the glass dark and legible against a deep garden background. Let mint and violet appear as narrow reflections that follow the curved edge. The light should move gently as the surface changes shape, leaving the content steady and easy to read.

The proposed MVP offers customization within Plasma. Candidate controls include tint, frost, rim intensity and motion. Keep appearance values in shared Theme Tokens and respect reduced motion. Broader Mood authoring and sharing are candidates for later releases. See the [product roadmap](https://github.com/CruxGarden/crux-garden/blob/codex/gyro-native/ROADMAP.md#plasma-mood) for scope.

Pearl is an opt-in native finish used to study that direction. The Crux Garden product choice leaves the library defaults unchanged.

## Pearl rim study

[Original left, Pearl right](evidence/pearl-comparison.png) · [Still](evidence/pearl.png)

Set `rimColor: "pearl"` on a native PlasmaProvider using the plasma material. The rim follows the normal of the fused shape, carrying mint across its crown and violet underneath. `pearlTint` supplies the base color and `pearlescence` sets the spectral contribution from 0 to 1. The study uses 0.30. The existing rim, rimWidth, highlight, edgeLine and shimmer controls still apply. Set shimmerSpeed to zero to freeze the traveling reflection. Reduced motion freezes it automatically.

Run `./build/plasma-lab --pearl`. P switches finishes, Space pauses and the slider changes pearlescence. Optionally set `PLASMA_DEMO_ICON` to the absolute path of a transparent PNG. The recorded example uses the Gyro mark with Cormorant Garamond and Outfit from the Crux Garden font set. Their SIL licenses are bundled in [qml/fonts](qml/fonts). For matched captures run `./build/plasma-reel "$PWD/qml" "$PWD/build/pearl" "$(command -v ffmpeg)" --pearl`.

## Run the examples

Use Node 22.19.0 from the parent, Qt 6.8+ with Quick, Quick Controls, OpenGL, Network, Multimedia and Quick Test, CMake 3.21+, Ninja and C++17. Tested with Qt 6.9.3 on Apple Silicon. Set CMAKE_PREFIX_PATH to the Qt kit directory containing lib/cmake/Qt6. The material renderer requires desktop OpenGL 3.3 core, multiple render targets and renderable half-float textures.

From this directory, with the desktop display available, run

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DPLASMA_TEST_GL=ON
cmake --build build --parallel
ctest --test-dir build --output-on-failure
./build/plasma-lab
./build/plasma-lab --gallery
```

Close each example before starting the next. Drag the panels or focus one and use the arrow keys. Space toggles motion, B samples callback intervals for 15 seconds and F11 toggles fullscreen. Try the overlay to sample a second live field. Tap either side of the portrait gallery to change material. The demos live in [Main.qml](qml/Main.qml) and [Gallery.qml](qml/Gallery.qml).

For a headless runner leave PLASMA_TEST_GL off. Only the source import, math and software-backed interaction tests run there. [CI](../.github/workflows/plasma-native.yml) also tests the installed import. A software run gives no evidence about the materials.

## Install and embed

```sh
cmake --install build --prefix "$PWD/stage"
```

Add the stage prefix to the consumer's CMAKE_PREFIX_PATH and use `find_package(PlasmaNative 0.1 CONFIG REQUIRED)`. The package exports `PlasmaNative_QML_IMPORT_PATH`, normally `<prefix>/lib/qml`. Pass that path to QQmlEngine::addImportPath before loading QML. The shared plugin loads by URI. Install a compatible Qt runtime and its QML modules separately. The staging step installs the library and notices. The example executables stay in the build tree.

Follow [src/main.cpp](src/main.cpp) for startup order. Request the OpenGL 3.3 core surface format before creating QGuiApplication. Set QQuickWindow's graphics API to OpenGL and the Quick Controls style to Basic before creating any windows. A minimal scene is

```qml
import QtQuick
import Crux.Plasma 1.0

Window {
    width: 800
    height: 520
    visible: true
    PlasmaProvider {
        id: field
        anchors.fill: parent
        material: "crystal"
        mood: "aurora"
        Plasma {
            x: 90
            y: 120
            width: 280
            height: 160
            draggable: true
            padding: 20
            PlasmaButton {
                anchors.centerIn: parent
                text: "Change mood"
                onClicked: field.mood = field.mood === "aurora" ? "ember" : "aurora"
            }
        }
    }
}
```

## QML API

### PlasmaProvider

One provider draws one shared field behind its children. Layout and focus belong to Qt Quick. Child surfaces discover their nearest provider, or accept an explicit provider. Use the provider object for settings, defaults and runtime operations in place of the React hooks. Dimensions and offsets are logical pixels.

| Setting | Default and behavior |
| --- | --- |
| material | plasma, crystal, metal, mercury, wood, stone or cloud. Defaults to plasma. |
| mood, theme | tidal, aurora or ember. A custom mood supplies colors (three RGB hex strings), blend and spring with stiffness and damping. Theme defaults to auto using the system palette, with light and dark overrides. |
| radius, blend, viscosity, stretch, flow | 26, mood blend, 0.5, 1, 0. The derived spring is readable. |
| tint, tintOpacity, frost, elevation | White, 0, 0, 0.35. Use tintOpacity for the material. Item.opacity composites the Qt item. |
| smoothness, refraction, dispersion, rim, rimWidth, highlight, edgeLine, shimmer, shimmerSpeed, glow, wash, grain | Each defaults to 1. rimColor accepts iridescent (default), pearl, tint or a hex color. |
| pearlTint, pearlescence | The optional Pearl finish defaults to #9ff3e4 and 0.30. |
| lightDir, roughness, anisotropy | [-0.42, -0.62, 0.66], 0.28, 0. |
| edge, edgeScale, edgeSharpness, thickness, tension | 0, 0.01, 0, 18, 0. |
| ground, backgroundBlur | field or clear, blur defaults to 0. For a flat background set solidBackground and backgroundColor. |
| imageSource, sourceItem, videoSink | URL, same-window Item, or a QVideoSink. Use one source at a time. See below. |
| canvas, canvasTarget, canvasItem, fieldZ | Automatic placement by default, z = -1. Set canvas to false and add a viewport-sized PlasmaCanvas to place it elsewhere. canvasItem exposes the rendered item for another field. |
| grid, magnet | 24, 40. |
| pointerDrop, pointerPull, ambientDrops | true, true, false. Call pulse(x, y, strength) in provider coordinates or bump(amount) to inject energy. |
| formIn, formOut, formSpeed | true, false, 1. |
| quality, maxPixels, maxSurfaces | 1.25, 2600000, 16. Visible shapes beyond the budget are culled in registration order with a warning. A budget beyond the GPU's uniform capacity reports a render error. |
| reducedMotion, paused | The macOS preference is sampled every second. Bind reducedMotion explicitly to override it or supply a preference on another host. paused stops the automatic clock. snapshot(seconds) advances a controlled step. Hidden windows stop the clock. |
| scrollView, freezeOnScroll | Optional Flickable and opt-in freeze during movement with a viewport above and below. |
| style | [PlasmaStyle](qml/PlasmaStyle.qml) supplies writable control, focus, fallback, type and timing properties. This module has no dependency on the app's Mood Builder. |
| supported, renderError, diagnostics, imageStatus | Read-only status including pass count, effect dimensions and surface budget. Unsupported rendering uses tinted gradient panels with interactive content. |

Local files and qrc URLs use QImageReader. Data and HTTP(S) URLs use the engine's network manager with a 15-second transfer timeout and 32 MiB response limit. A replacement cancels the pending request. Check imageStatus for empty, loading, ready, error or video. An image URL takes priority over video. Video frames convert to a CPU image before upload. A live sourceItem uses a Qt layer or another provider's canvasItem. Keep it in the same window and avoid feedback loops. Source ordering can introduce a frame of delay. For a clear overlay, position the canvas over its source and match their geometry.

### Plasma

Set width, height and position as for an Item. Children live inside contentItem. The provider supplies radius, tint, tintOpacity, frost, elevation, formIn and formOut unless overridden. The surface defaults to fuse enabled, lean 10, padding 0, draggable false, snap true and an empty group. Set lean to zero to disable it. Joined sides reduce their padding. Read joined, joinedSides and dragging. Call pulse(strength) for a centered pulse.

Use defaultOffset for initial placement or update offset with a Qt.point for spring-driven movement. Listen for dragStarted, dragEnded(targetOffset), joinChanged(isJoined), formingStarted and formed. Snap operates within a group. An explicit bounds Item replaces the provider's 8-pixel inset. Dragging allows 40 pixels of overshoot before release. Arrow keys move a focused draggable panel by the grid step.

### Controls

Use standard Qt properties such as enabled, text, font, Accessible.name and focus. Set an accessible name for controls without a visible label. [The interaction tests](tests/qml/tst_controls.qml) include complete compositions.

- PlasmaButton offers sm, md and lg heights of 32, 40 and 48, solid, lean, tint, tintOpacity, radius, fuse, frost and elevation. Use onClicked. The panel property exposes its surface.
- PlasmaSwitch uses checked and checkedTint. For controlled selection bind controlledChecked and handle requested(next).
- PlasmaSlider uses from, to, stepSize and value, defaulting to 0–100 in steps of 1. Bind controlledValue and handle requested(next) for externally owned values. Both switch and slider expose panel.
- PlasmaTabs takes a string defaultValue or controlledValue, horizontal or vertical orientation and emits selected(value). Place PlasmaTab children with distinct string values and text inside PlasmaTabList. A PlasmaTabPanel with matching value creates its sourceComponent while active.
- PlasmaAccordion takes an array defaultValue or controlledValue and a single or multiple type. Handle selected(values). PlasmaAccordionItem takes a string value, title and bodyComponent. Its trigger and bodyItem expose the focus target and content container.

### Reference tests and media

Use the parent repository's dependencies for esbuild, React and Playwright. Install the matching Chromium browser if absent. Use a Python virtual environment for the capture tooling.

```sh
(cd .. && npm ci && npm run verify && npm run build:site && npm run test:browser)
(cd web && npm ci && npm run build)
python3 -m pip install -r tools/requirements.txt
ctest --test-dir build -R capture --output-on-failure
env -u ELECTRON_RUN_AS_NODE PLASMA_CAPTURE="$PWD/build/captures" web/node_modules/.bin/electron ./web --user-data-dir="$PWD/build/electron-data"
python3 tools/pixels.py build/captures
python3 tools/preview.py
```

The renderer comparison requires the GL tests enabled, a common display scale and matching physical frame sizes. Review the GPU names in the logs. Run `(cd web && npm start)` for the interactive web host. The preview tool drives the native windows with scripted input, captures frames via Qt and encodes silent H.264 video into preview/. The portrait clip is a desktop window sized for phone viewing. The [performance report](PERFORMANCE.md) includes the equal-work stress tests, CPU and device GPU measurements at 60 updates per second, and the earlier windowed callback runs.

### Comparing Metal on Apple Silicon

With the Qt kit's qsb executable available at configure time, Apple test builds add plasma-metal. It runs the Stress.qml benchmarks with a direct Metal pass graph and Qt Quick texture presentation. The interactive gallery and installable provider still use OpenGL. See the [three-host results and commands](PERFORMANCE.md) before interpreting timings.

Run `python3 tools/metal_pixels.py` first to compare the complete offscreen frames for all seven materials. Then `python3 tools/stress.py --metal --repeat 3 --frames 512 --scenes 1080p 1080p-16-frost` rotates all three hosts. Run tests sequentially on the same 2× display. Batch sizes and fixed submission rates are documented in the report.

### License

[MIT](LICENSE) covers this module and the pinned Plasma source. Qt and codec runtimes are separate dependencies. This repository ships no Qt or FFmpeg binaries. The tested Qt Multimedia backend reported FFmpeg 7.1.1, LGPL 2.1 or later. Before redistribution, inventory the linked libraries, plugins and codecs, select the appropriate Qt license and review notices, source availability and relinking requirements against the actual bundle. See [Qt licensing](https://doc.qt.io/qt-6/licensing.html), [Qt's LGPL obligations](https://www.qt.io/development/open-source-lgpl-obligations) and [Qt Multimedia](https://doc.qt.io/qt-6/qtmultimedia-index.html). Distribution review remains open.
