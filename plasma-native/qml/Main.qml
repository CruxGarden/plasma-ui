import Crux.Plasma 1.0
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

ApplicationWindow {
    id: win
    visible: true
    width: 1280
    height: 720
    color: "#101a19"
    title: "Plasma Native — upstream material laboratory"
    property alias materialIndex: materials.currentIndex
    property alias moodIndex: moodPicker.currentIndex
    property alias frost: frostSlider.value
    property alias tintStrength: tintSlider.value
    property bool manualClock: false
    readonly property bool rendering: provider.supported
    property alias showOverlay: overlayToggle.checked
    minimumWidth: 950
    minimumHeight: 540
    readonly property color accent: "#adf2dd"
    readonly property color faint: "#ccdbec"
    readonly property color line: "#5089c2cf"
    readonly property color fill: "#73102537"
    readonly property color activeFill: "#b4366271"
    component LabButton: Button {
        id: action
        implicitHeight: 34
        implicitWidth: implicitContentWidth + 32
        font.pixelSize: 14
        background: Rectangle {
            radius: 12
            color: action.checked || action.hovered || action.down ? win.activeFill : win.fill
            border.color: action.visualFocus ? win.accent : win.line
        }
        contentItem: Text {
            text: action.text
            font: action.font
            color: win.accent
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
    }
    component Selector: ComboBox {
        id: select
        implicitHeight: 34
        background: Rectangle {
            radius: 12
            color: select.hovered ? win.activeFill : win.fill
            border.color: select.visualFocus ? win.accent : win.line
        }
        indicator: Text {
            text: "⌄"
            color: win.accent
            font.pixelSize: 18
            x: select.width - 26
            y: 4
        }
        contentItem: Text {
            leftPadding: 9
            text: select.currentText
            font.pixelSize: 14
            color: win.accent
            verticalAlignment: Text.AlignVCenter
        }
    }
    component Adjust: Slider {
        id: adjust
        stepSize: .01
        implicitHeight: 28
        padding: 6
        background: Rectangle {
            x: adjust.leftPadding
            y: (adjust.height - height) / 2
            width: adjust.availableWidth
            height: 4
            radius: 2
            color: win.line
            Rectangle {
                width: parent.width * adjust.visualPosition
                height: 4
                radius: 2
                color: win.accent
            }
        }
        handle: Rectangle {
            width: 15
            height: 15
            radius: 8
            color: win.accent
            border.color: adjust.visualFocus ? win.faint : win.accent
            x: adjust.leftPadding + (adjust.availableWidth - width) * adjust.visualPosition
            y: (adjust.height - height) / 2
        }
    }
    property bool scripted: false
    property int count: 4
    property var samples: []
    property real startTime: 0
    property bool measuring: false
    Shortcut {
        sequence: "Escape"
        onActivated: overlayToggle.checked = false
    }
    function advance(dt) {
        provider.snapshot(dt);
        if (overlay.item)
            overlay.item.tick(dt);
    }
    function beginBench() {
        samples = [];
        startTime = Date.now();
        measuring = true;
    }
    FrameAnimation {
        running: win.measuring
        onTriggered: {
            let a = win.samples;
            a.push(frameTime * 1000);
            if (Date.now() - win.startTime >= 15000) {
                win.measuring = false;
                a.sort((x, y) => x - y);
                let mean = a.reduce((x, y) => x + y, 0) / a.length;
                console.log("PLASMA_BENCH " + JSON.stringify({
                    engine: "qt",
                    metric: "animation_callback_interval_ms",
                    count: win.count,
                    material: provider.material,
                    width: provider.width,
                    height: provider.height,
                    quality: provider.quality,
                    maxPixels: provider.maxPixels,
                    mood: provider.mood,
                    frost: provider.frost,
                    tintOpacity: provider.tintOpacity,
                    scripted: win.scripted,
                    dpr: Screen.devicePixelRatio,
                    samples: a.length,
                    mean: mean,
                    p50: a[Math.floor((a.length - 1) * .5)],
                    p95: a[Math.floor((a.length - 1) * .95)],
                    p99: a[Math.floor((a.length - 1) * .99)]
                }));
            }
        }
    }
    Shortcut {
        sequence: "F11"
        onActivated: win.visibility = win.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen
    }
    Shortcut {
        sequence: "B"
        onActivated: win.beginBench()
    }
    Shortcut {
        sequence: "Space"
        onActivated: win.scripted = !win.scripted
    }
    PlasmaProvider {
        id: provider
        paused: win.manualClock
        anchors.fill: parent
        theme: "dark"
        mood: moodPicker.currentText
        material: materials.currentText
        frost: frostSlider.value
        tintOpacity: tintSlider.value
        quality: qualitySlider.value
        maxSurfaces: Math.max(16, win.count + 1)
        formIn: true
        formOut: true
        Plasma {
            x: 24
            y: 24
            width: parent.width - 48
            height: 144
            fuse: false
            lean: 0
            padding: 22
            ColumnLayout {
                anchors.fill: parent
                spacing: 7
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "Plasma Native"
                        color: "white"
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    Selector {
                        id: materials
                        Accessible.name: "Material"
                        model: provider.materialNames
                        implicitWidth: 130
                    }
                    Selector {
                        id: moodPicker
                        Accessible.name: "Mood"
                        model: ["tidal", "aurora", "ember"]
                        implicitWidth: 110
                    }
                    LabButton {
                        id: overlayToggle
                        text: "Overlay"
                        checkable: true
                    }
                    LabButton {
                        text: win.scripted ? "Stop motion" : "Motion"
                        onClicked: win.scripted = !win.scripted
                    }
                    LabButton {
                        text: win.measuring ? "Measuring…" : "Benchmark 15s"
                        enabled: !win.measuring
                        onClicked: win.beginBench()
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "Frost"
                        color: "white"
                    }
                    Adjust {
                        id: frostSlider
                        Accessible.name: "Frost"
                        from: 0
                        to: 1
                        value: 0
                        Layout.fillWidth: true
                    }
                    Label {
                        text: "Tint"
                        color: "white"
                    }
                    Adjust {
                        id: tintSlider
                        Accessible.name: "Tint"
                        from: 0
                        to: 1
                        value: 0
                        Layout.fillWidth: true
                    }
                    Label {
                        text: "Quality"
                        color: "white"
                    }
                    Adjust {
                        id: qualitySlider
                        Accessible.name: "Quality"
                        from: .25
                        to: 2
                        value: 1.25
                        Layout.fillWidth: true
                    }
                    LabButton {
                        text: "−"
                        Accessible.name: "Remove surface"
                        enabled: win.count > 2
                        onClicked: win.count--
                    }
                    Label {
                        text: win.count + " surfaces"
                        horizontalAlignment: Text.AlignHCenter
                        color: win.faint
                        Layout.preferredWidth: 84
                    }
                    LabButton {
                        text: "+"
                        Accessible.name: "Add surface"
                        enabled: win.count < 16
                        onClicked: win.count++
                    }
                }
                Label {
                    text: provider.supported ? "Drag or use arrow keys. Space toggles motion. B measures callback intervals. F11 fullscreen." : "Fallback   " + provider.renderError
                    color: win.faint
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
        }
        Repeater {
            model: win.count
            Plasma {
                required property int index
                width: (provider.width - 132) / 4
                height: Math.min(152, (provider.height - 252) / Math.ceil(win.count / 4) - 12)
                x: 48 + (index % 4) * (width + 12)
                y: 212 + Math.floor(index / 4) * (height + 12)
                offset: win.scripted ? Qt.point(Math.sin(provider.time * .8 + index) * 38, Math.cos(provider.time * .65 + index) * 28) : null
                draggable: !win.scripted
                padding: 16
                group: "workspace"
                Accessible.name: label.text
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: ["Garden", "Vibe", "Build", "Gyro", "Media", "Home", "Network", "Settings"][index % 8]
                    color: "white"
                    font.pixelSize: 19
                }
            }
        }
    }

    Loader {
        id: overlay
        anchors.fill: parent
        active: overlayToggle.checked
        sourceComponent: PlasmaProvider {
            ground: "clear"
            paused: win.manualClock
            function tick(dt) {
                snapshot(dt);
                controls.snapshot(dt);
            }
            sourceItem: provider.canvasItem
            theme: "dark"
            canvas: false
            maxSurfaces: 4
            PlasmaCanvas {
                anchors.fill: parent
            }
            Plasma {
                anchors.centerIn: parent
                width: 400
                height: 252
                frost: .55
                tint: "#122535"
                tintOpacity: .68
                padding: 0
            }
            PlasmaProvider {
                id: controls
                anchors.fill: parent
                ground: "clear"
                paused: win.manualClock
                blend: 12
                maxSurfaces: 3
                tintOpacity: .18
                theme: "dark"
                Column {
                    width: 344
                    anchors.centerIn: parent
                    spacing: 18
                    Label {
                        text: "Clear ground"
                        color: "white"
                        font.pixelSize: 24
                    }
                    PlasmaSwitch {
                        text: "Scripted motion"
                        controlledChecked: win.scripted
                        onRequested: next => win.scripted = next
                    }
                    PlasmaSlider {
                        Accessible.name: "Frost"
                        width: parent.width
                        controlledValue: frostSlider.value * 100
                        onRequested: next => frostSlider.value = next / 100
                    }
                    PlasmaButton {
                        text: "Close overlay"
                        tint: win.accent
                        solid: true
                        onClicked: overlayToggle.checked = false
                    }
                }
            }
        }
    }
}
