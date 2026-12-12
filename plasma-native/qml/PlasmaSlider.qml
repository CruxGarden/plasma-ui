import QtQuick
import QtQuick.Controls

Slider {
    id: control
    from: 0
    to: 100
    stepSize: 1
    snapMode: Slider.SnapAlways
    property real radius: 14
    property real lean: 0
    property color tint: track.provider ? track.provider.tint : "white"
    property real tintOpacity: track.provider ? track.provider.tintOpacity : 0
    readonly property alias panel: track
    property var controlledValue: undefined
    signal requested(real next)
    property bool ready: false
    function normalized(v) {
        let upper = Math.max(from, to), step = stepSize > 0 && isFinite(stepSize) ? stepSize : 1;
        let clamped = Math.max(from, Math.min(upper, isFinite(v) ? v : (from + upper) / 2));
        let steps = Math.min(Math.round((clamped - from) / step), Math.floor((upper - from) / step + 1e-10));
        return Number((from + steps * step).toPrecision(15));
    }
    function sync() {
        let next = normalized(controlledValue === undefined ? value : controlledValue);
        if (value !== next)
            value = next;
    }
    Component.onCompleted: {
        ready = true;
        sync();
    }
    onStepSizeChanged: if (ready)
        sync()
    onFromChanged: if (ready)
        sync()
    onToChanged: if (ready)
        sync()
    onControlledValueChanged: if (ready)
        sync()
    onValueChanged: if (ready && controlledValue === undefined)
        sync()
    onMoved: {
        requested(normalized(value));
        sync();
    }
    implicitHeight: 28
    implicitWidth: 160
    padding: 4
    opacity: enabled ? 1 : track.style.disabledSlider
    background: Plasma {
        id: track
        x: 0
        y: 0
        width: control.width
        height: control.height
        radius: control.radius
        lean: control.enabled ? control.lean : 0
        tint: control.tint
        tintOpacity: control.tintOpacity
        Rectangle {
            x: 4
            y: 4
            width: 20 + Math.max(0, parent.width - 28) * control.visualPosition
            height: 20
            radius: 10
            color: track.style.sliderFill
        }
    }
    handle: Rectangle {
        x: control.leftPadding + (control.availableWidth - width) * control.visualPosition + track.lx
        y: (control.height - height) / 2 + track.ly
        width: 20
        height: 20
        radius: 10
        color: track.style.thumb
        PlasmaFocus {
            shown: control.visualFocus
            radius: 15
            style: track.style
        }
    }
}
