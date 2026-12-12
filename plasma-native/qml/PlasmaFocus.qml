import QtQuick

Rectangle {
    required property bool shown
    required property PlasmaStyle style
    anchors.fill: parent
    anchors.margins: -5
    color: "transparent"
    border.width: 2
    border.color: style.focus
    visible: shown
}
