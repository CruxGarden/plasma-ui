import QtQuick
import QtQuick.Controls
import Crux.Plasma 1.0

Window {
    id: scene
    title: "Crux Garden · Plasma"
    visible: true
    width: 540
    height: 540
    minimumWidth: 360
    minimumHeight: 380
    property bool manualClock: false
    property bool pearl: true
    property url iconSource: ""
    property bool playing: !field.reducedMotion
    readonly property bool rendering: field.supported
    readonly property real phase: field.time * Math.PI / 6
    readonly property color ink: "#eef4f6"
    readonly property color accent: "#9ff3e4"
    readonly property color track: "#434f51"
    readonly property color base: "#050b12"
    readonly property color panel: "#101c1d"
    function advance(dt) {
        field.snapshot(dt);
    }
    FontLoader {
        id: lettering
        source: "fonts/CormorantGaramond-Latin.ttf"
    }
    FontLoader {
        id: interfaceFont
        source: "fonts/Outfit-Regular.ttf"
    }
    Shortcut {
        sequence: "P"
        onActivated: scene.pearl = !scene.pearl
    }
    Shortcut {
        sequence: "Space"
        onActivated: scene.playing = !scene.playing
    }
    PlasmaProvider {
        id: field
        anchors.fill: parent
        paused: scene.manualClock || !scene.playing
        function redraw() {
            if (paused && !scene.manualClock)
                Qt.callLater(snapshot, 0);
        }
        onPearlescenceChanged: redraw()
        onRimColorChanged: redraw()
        onReducedMotionChanged: if (reducedMotion)
            scene.playing = false
        theme: "dark"
        mood: ({
                colors: [String(scene.base), "#0b2c29", "#0b5949"],
                blend: 54,
                spring: {
                    stiffness: 120,
                    damping: 11
                }
            })
        formIn: false
        quality: 2
        maxSurfaces: 4
        flow: reducedMotion ? 0 : .54
        viscosity: .46
        pointerDrop: false
        pointerPull: false
        tint: scene.panel
        tintOpacity: .82
        rimColor: scene.pearl ? "pearl" : "iridescent"
        pearlTint: scene.accent
        pearlescence: strength.value
        rim: 1.19
        rimWidth: 1.34
        highlight: .74
        edgeLine: .85
        grain: .4
        glow: .4
        Plasma {
            id: plaque
            width: Math.min(406, field.width - 54)
            height: width * .395
            x: (field.width - width) / 2
            y: (field.height - height - 96) / 2 + 4 * Math.cos(scene.phase)
            radius: 40
            lean: 0
            draggable: true
            snap: false
            Row {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -14
                spacing: 9
                Image {
                    visible: source.toString() !== ""
                    source: scene.iconSource
                    anchors.verticalCenter: parent.verticalCenter
                    width: plaque.width * .17
                    height: width
                    mipmap: true
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Crux Garden"
                    font.family: lettering.name
                    font.weight: Font.Medium
                    font.pixelSize: Math.round(plaque.width * (scene.iconSource.toString() ? .105 : .13))
                    font.letterSpacing: .65
                    color: scene.ink
                }
            }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 30
                text: "grow anything"
                font.family: interfaceFont.name
                font.pixelSize: 16
                font.letterSpacing: 4
                color: scene.accent
            }
        }
        Plasma {
            id: bar
            width: 246
            height: 62
            x: (field.width - width) / 2 + Math.min(54, (field.width - width) / 2 - 24) * Math.sin(scene.phase)
            y: (field.height + plaque.height - 96) / 2 + 33 + 25 * Math.cos(scene.phase)
            radius: height / 2
            lean: 0
            AbstractButton {
                id: play
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                height: 44
                Accessible.name: scene.playing ? "Pause motion" : "Play motion"
                onClicked: scene.playing = !scene.playing
                background: Rectangle {
                    color: scene.panel
                    radius: width / 2
                    border.color: play.visualFocus || play.hovered ? scene.accent : scene.track
                }
                contentItem: Text {
                    text: scene.playing ? "Ⅱ" : "▶"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font.pixelSize: 16
                    color: scene.ink
                }
            }
            Slider {
                id: strength
                x: 72
                width: 150
                height: 44
                anchors.verticalCenter: parent.verticalCenter
                Accessible.name: "Pearlescence"
                from: 0
                to: 1
                value: .30
                stepSize: .01
                onMoved: scene.pearl = true
                background: Rectangle {
                    anchors.centerIn: parent
                    width: strength.availableWidth
                    height: 3
                    radius: 2
                    color: scene.track
                }
                handle: Rectangle {
                    x: strength.leftPadding + strength.visualPosition * (strength.availableWidth - width)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14
                    radius: 7
                    color: scene.accent
                    border.width: strength.visualFocus ? 2 : 0
                    border.color: scene.ink
                }
            }
        }
    }
}
