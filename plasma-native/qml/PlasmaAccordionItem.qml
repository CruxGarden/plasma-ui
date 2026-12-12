import QtQuick
import QtQuick.Controls

Plasma {
    id: root
    required property string value
    property string title: ""
    property Component bodyComponent
    property var accordion: {
        let p = parent;
        while (p) {
            if (p.isPlasmaAccordion === true)
                return p;
            p = p.parent;
        }
        return null;
    }
    readonly property bool expanded: !!accordion && accordion.value.indexOf(value) >= 0
    radius: 22
    lean: 0
    readonly property alias trigger: header
    readonly property alias bodyItem: body
    padding: 0
    implicitHeight: header.height + body.height
    height: implicitHeight
    function focusHeader() {
        header.forceActiveFocus();
    }
    Component.onCompleted: if (accordion)
        accordion.register(root)
    Component.onDestruction: if (accordion)
        accordion.unregister(root)
    Column {
        width: parent.width
        Button {
            id: header
            width: parent.width
            height: implicitContentHeight + root.style.fontSize * 1.7
            font.pixelSize: root.style.fontSize
            horizontalPadding: font.pixelSize * 1.25
            Accessible.name: root.title
            Accessible.description: root.expanded ? qsTr("Expanded") : qsTr("Collapsed")
            opacity: enabled ? 1 : root.style.disabledButton
            text: root.title + (root.expanded ? "  ▾" : "  ▸")
            background: Item {
                PlasmaFocus {
                    shown: header.visualFocus
                    radius: root.radius
                    style: root.style
                }
            }
            contentItem: Text {
                text: header.text
                font: header.font
                color: root.style.ink
            }
            onClicked: if (root.accordion)
                root.accordion.toggle(root.value)
            Keys.onPressed: event => {
                if (root.accordion && root.accordion.navigate(root, event.key))
                    event.accepted = true;
            }
        }
        Item {
            id: body
            width: parent.width
            height: root.expanded ? loader.implicitHeight + root.style.fontSize : 0
            visible: root.expanded || height > 0
            Accessible.role: Accessible.Pane
            Accessible.name: root.title
            Accessible.ignored: !root.expanded
            onEnabledChanged: if (!enabled && activeFocus)
                root.focusHeader()
            clip: true
            enabled: root.expanded
            Behavior on height {
                NumberAnimation {
                    duration: root.provider && root.provider.reducedMotion ? 0 : root.style.accordionDuration
                }
            }
            Loader {
                id: loader
                x: root.style.fontSize * 1.25
                width: Math.max(0, parent.width - 2 * x)
                sourceComponent: root.bodyComponent
                active: true
            }
        }
    }
}
