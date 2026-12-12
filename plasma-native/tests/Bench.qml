import QtQuick
import Crux.Plasma 1.0

Window {
    id: win
    required property var spec
    visible: true
    width: spec.width
    height: spec.height
    property var values: []
    property real elapsed: 0
    PlasmaProvider {
        id: field
        anchors.fill: parent
        formIn: false
        reducedMotion: false
        theme: "dark"
        pointerDrop: false
        pointerPull: false
        material: win.spec.material
        quality: win.spec.quality
        maxSurfaces: 16
        Repeater {
            model: win.spec.count
            Plasma {
                required property int index
                lean: 0
                width: field.width * .19
                height: field.height * .18
                x: field.width * (.04 + .24 * (index % 4)) + (win.spec.scripted ? Math.round(Math.sin(win.elapsed * .001 + index) * 24) : 0)
                y: field.height * (.05 + .24 * Math.floor(index / 4))
            }
        }
    }
    FrameAnimation {
        running: true
        onTriggered: {
            win.elapsed += frameTime * 1000;
            if (win.elapsed < 2000)
                return;
            if (!field.supported || field.diagnostics.surfaces !== win.spec.count) {
                Qt.exit(9);
                return;
            }
            win.values.push(frameTime * 1000);
            if (win.elapsed >= 17000) {
                running = false;
                console.log("BENCH_DATA " + JSON.stringify({
                    samples: win.values,
                    dpr: Screen.devicePixelRatio,
                    width: win.width,
                    height: win.height,
                    effect: [field.diagnostics.width, field.diagnostics.height]
                }));
                Qt.quit();
            }
        }
    }
}
