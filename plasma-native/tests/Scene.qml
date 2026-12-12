import QtQuick
import Crux.Plasma 1.0

Window {
    id: win
    required property var spec
    width: spec.width
    height: spec.height
    color: "#101a19"
    visible: true
    property var current
    property var info: layerItem.item ? layerItem.item.diagnostics : ({})
    function select(index) {
        layerItem.active = false;
        current = spec.cases[index];
        layerItem.active = true;
        let p = layerItem.item;
        for (let key in current.settings || {})
            p[key] = current.settings[key];
        p.surfaces.forEach(s => s.elevNow = s.elevation);
        if (current.bars)
            p.sourceItem = bars;
        p.time = 0;
        p.liveColors = [];
        p.liveBlend = p.blend;
        p.snapshot(.016);
        if (current.pulse)
            p.pulse(current.pulse[0], current.pulse[1], current.pulse[2]);
        for (let n = 1; n <= (current.steps || 0); n++) {
            p.shift = n * 5;
            p.snapshot(.016);
        }
    }
    function refresh() {
        // The live layer is now ready. Repaint the same frozen scene without
        // resampling the desktop pointer or advancing per-frame interpolation.
        layerItem.item.canvasItem.update();
    }
    Rectangle {
        id: bars
        visible: !!win.current && win.current.bars === true
        width: 64
        height: 64
        color: "red"
        Rectangle {
            width: 64
            height: 32
            y: 32
            color: "blue"
        }
    }
    Loader {
        id: layerItem
        anchors.fill: parent
        active: false
        sourceComponent: PlasmaProvider {
            id: field
            property real shift: 0
            paused: true
            material: win.current.material
            theme: "dark"
            quality: 2
            formIn: false
            reducedMotion: false
            Repeater {
                model: win.spec.boxes
                Plasma {
                    required property var modelData
                    required property int index
                    x: modelData[0] + (index === 2 ? field.shift : 0)
                    y: modelData[1]
                    width: modelData[2]
                    height: modelData[3]
                    fuse: index !== 3
                    lean: 0
                }
            }
        }
    }
}
