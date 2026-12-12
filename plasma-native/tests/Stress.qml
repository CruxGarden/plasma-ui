import QtQuick
import Crux.Plasma 1.0

PlasmaProvider {
    id: field
    required property var spec
    property int frameIndex: 0
    width: spec.width
    height: spec.height
    paused: true
    formIn: false
    reducedMotion: false
    theme: "dark"
    pointerDrop: false
    pointerPull: false
    material: spec.material
    quality: 2
    maxPixels: spec.width * spec.height * 4
    maxSurfaces: 16
    frost: spec.frost
    tintOpacity: spec.tintOpacity
    backgroundBlur: spec.blur

    function tick(n) {
        frameIndex = n;
        snapshot(.016);
    }
    Repeater {
        model: field.spec.count
        Plasma {
            required property int index
            lean: 0
            width: Math.round(field.width * .19)
            height: Math.round(field.height * .18)
            x: Math.round(field.width * (.04 + .24 * (index % 4) + .025 * Math.sin(.016 * field.frameIndex + index)))
            y: Math.round(field.height * (.05 + .24 * Math.floor(index / 4)))
        }
    }
}
