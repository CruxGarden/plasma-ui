import QtQuick
import QtQuick.Controls

Button {
    id: control
    property bool solid: false
    property string size: "md"
    property real radius: size === "sm" ? 16 : size === "lg" ? 24 : 20
    property real lean: 6
    property color tint: surface.provider ? surface.provider.tint : "white"
    property real tintOpacity: solid ? .9 : (surface.provider ? surface.provider.tintOpacity : 0)
    property alias fuse: surface.fuse
    property alias frost: surface.frost
    property alias elevation: surface.elevation
    readonly property alias panel: surface
    readonly property real luminance: (.2126 * tint.r + .7152 * tint.g + .0722 * tint.b) * tintOpacity + .12 * (1 - tintOpacity)
    font.pixelSize: surface.style.fontSize * (size === "sm" ? .875 : size === "lg" ? 1.0625 : 1)
    horizontalPadding: font.pixelSize * (size === "sm" ? 1 : size === "lg" ? 1.5 : 1.25)
    implicitHeight: size === "sm" ? 32 : size === "lg" ? 48 : 40
    implicitWidth: Math.max(implicitContentWidth + leftPadding + rightPadding, implicitHeight)
    background: Plasma {
        id: surface
        radius: control.radius
        lean: control.enabled ? control.lean : 0
        tint: control.tint
        tintOpacity: control.tintOpacity
        showFocus: control.visualFocus
    }
    contentItem: Text {
        text: control.text
        font: control.font
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: control.luminance > .45 ? surface.style.darkInk : surface.style.ink
        opacity: control.enabled ? 1 : surface.style.disabledButton
        transform: Translate {
            x: surface.lx
            y: surface.ly
        }
        scale: surface.pulseScale
    }
    property point pressOrigin: Qt.point(width / 2, height / 2)
    onPressed: pressOrigin = visualFocus ? Qt.point(width / 2, height / 2) : Qt.point(pressX, pressY)
    onCanceled: pressOrigin = Qt.point(width / 2, height / 2)
    onClicked: {
        if (!surface.provider)
            return;
        let p = mapToItem(surface.provider, pressOrigin.x, pressOrigin.y);
        surface.provider.pulse(p.x, p.y, .5);
    }
}
