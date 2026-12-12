import QtQuick
import Crux.Plasma 1.0

Window {
    id: gallery
    title: "Plasma Native · Material gallery"
    visible: true
    width: 432
    height: 768
    minimumWidth: 360
    minimumHeight: 640
    property bool manualClock: false
    property real seconds: 0
    property int index: 0
    property bool autoplay: !field.reducedMotion
    readonly property bool rendering: field.supported
    readonly property var names: ["Plasma", "Crystal", "Metal", "Mercury", "Wood", "Stone", "Cloud"]
    readonly property var moods: ["tidal", "aurora", "ember", "tidal", "ember", "aurora", "tidal"]
    readonly property color ink: "#f6f4ed"
    readonly property color detail: "#cee1dd"
    readonly property real phase: seconds * Math.PI * 2 / 3
    function go(i) {
        index = (i + 7) % 7;
        field.pulse(width * .45, height * .48, .78);
    }
    function advance(dt) {
        let prev = Math.floor(seconds / 3);
        seconds += dt;
        if (autoplay && Math.floor(seconds / 3) !== prev)
            go(index + 1);
        if (manualClock)
            field.snapshot(dt);
    }
    FrameAnimation {
        running: !gallery.manualClock && !field.reducedMotion && gallery.visible
        onTriggered: gallery.advance(Math.min(.05, frameTime))
    }
    Shortcut {
        sequence: "Right"
        onActivated: {
            gallery.autoplay = false;
            gallery.go(gallery.index + 1);
        }
    }
    Shortcut {
        sequence: "Left"
        onActivated: {
            gallery.autoplay = false;
            gallery.go(gallery.index - 1);
        }
    }
    Shortcut {
        sequence: "Space"
        onActivated: gallery.autoplay = !gallery.autoplay
    }
    PlasmaProvider {
        id: field
        anchors.fill: parent
        paused: gallery.manualClock
        theme: "dark"
        mood: gallery.moods[gallery.index]
        material: materialNames[gallery.index]
        formIn: false
        quality: 2
        maxSurfaces: 8
        viscosity: .36
        stretch: .75
        flow: .42
        blend: 52
        elevation: .55
        thickness: 24
        roughness: .19
        pointerDrop: false
        pointerPull: false
        rimWidth: 1.35
        Plasma {
            width: parent.width * .59
            height: width
            radius: width * .33
            lean: 0
            x: parent.width * .095 + 24 * Math.sin(gallery.phase)
            y: parent.height * .355 + 37 * Math.cos(gallery.phase)
        }
        Plasma {
            width: parent.width * .33
            height: width
            radius: width * .5
            lean: 0
            x: parent.width * .60 - 21 * Math.sin(gallery.phase + .5)
            y: parent.height * .31 - 46 * Math.cos(gallery.phase)
        }
        Plasma {
            width: parent.width * .22
            height: width
            radius: width * .5
            lean: 0
            x: parent.width * .67 + 20 * Math.cos(gallery.phase)
            y: parent.height * .63 + 38 * Math.sin(gallery.phase)
        }
        Plasma {
            width: parent.width * .12
            height: width
            radius: width * .5
            lean: 0
            x: parent.width * .14 + 36 * Math.sin(gallery.phase - .6)
            y: parent.height * .70 + 28 * Math.cos(gallery.phase)
        }
        Text {
            x: 32
            y: 46
            text: "CRUX GARDEN"
            color: gallery.detail
            font.pixelSize: 13
            font.letterSpacing: 3
            font.weight: Font.DemiBold
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 32
            y: 45
            text: "0" + (gallery.index + 1) + "   /   07"
            color: gallery.detail
            font.pixelSize: 15
            font.letterSpacing: 1
        }
        Text {
            x: 28
            y: 74
            text: gallery.names[gallery.index]
            font.family: "Georgia"
            font.pixelSize: Math.min(76, parent.width * .17)
            font.letterSpacing: -2
            color: gallery.ink
        }
        Text {
            x: 32
            y: parent.height - 111
            text: field.supported ? "Plasma Native" : "Fallback"
            font.pixelSize: 21
            font.weight: Font.Medium
            color: gallery.ink
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 32
            y: parent.height - 105
            text: field.mood.toUpperCase()
            font.pixelSize: 13
            font.letterSpacing: 2
            color: gallery.detail
        }
        Row {
            x: 32
            y: parent.height - 64
            spacing: 7
            Repeater {
                model: 7
                Rectangle {
                    required property int index
                    width: (field.width - 64 - 42) / 7
                    height: 3
                    radius: 2
                    color: gallery.index === index ? gallery.ink : field.style.fallbackBorder
                }
            }
        }
        TapHandler {
            onTapped: eventPoint => {
                gallery.autoplay = false;
                gallery.go(gallery.index + (eventPoint.position.x < field.width / 2 ? -1 : 1));
            }
        }
    }
}
