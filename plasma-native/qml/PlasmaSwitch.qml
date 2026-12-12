import QtQuick
import QtQuick.Controls

Switch {
    id: control
    property color checkedTint: track.style.checkedTint
    property real radius: 13
    property real lean: 4
    property color tint: track.provider ? track.provider.tint : "white"
    property real tintOpacity: track.provider ? track.provider.tintOpacity : 0
    readonly property alias panel: track
    property var controlledChecked: undefined
    signal requested(bool next)
    onToggled: {
        requested(checked);
        if (controlledChecked !== undefined)
            checked = controlledChecked;
    }
    onControlledCheckedChanged: if (controlledChecked !== undefined)
        checked = controlledChecked
    font.pixelSize: track.style.fontSize
    padding: 0
    spacing: font.pixelSize * .65
    implicitHeight: Math.max(26, implicitContentHeight)
    implicitWidth: 46 + (text ? spacing + implicitContentWidth : 0)
    opacity: enabled ? 1 : track.style.disabledSwitch
    indicator: Plasma {
        id: track
        width: 46
        height: 26
        x: 0
        y: (control.height - height) / 2
        radius: control.radius
        lean: control.enabled ? control.lean : 0
        tint: control.checked ? control.checkedTint : control.tint
        tintOpacity: control.checked ? .75 : control.tintOpacity
        showFocus: control.visualFocus
        Rectangle {
            width: 20
            height: 20
            radius: 10
            y: 3
            x: control.checked ? 23 : 3
            color: track.style.thumb
            Behavior on x {
                NumberAnimation {
                    duration: track.provider && track.provider.reducedMotion ? 0 : track.style.switchDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [.3, 1.5, .5, 1, 1, 1]
                }
            }
        }
    }
    contentItem: Text {
        text: control.text
        font: control.font
        color: track.style.ink
        verticalAlignment: Text.AlignVCenter
        leftPadding: control.indicator.width + control.spacing
    }
}
