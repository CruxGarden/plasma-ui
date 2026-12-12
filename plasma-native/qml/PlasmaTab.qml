import QtQuick
import QtQuick.Controls

PlasmaButton {
    id: root
    required property string value
    property var tabs: {
        let p = parent;
        while (p) {
            if (p.isPlasmaTabs === true)
                return p;
            p = p.parent;
        }
        return null;
    }
    readonly property bool selected: tabs && tabs.value === value
    radius: 18
    lean: 0
    tintOpacity: selected ? .3 : (panel.provider ? panel.provider.tintOpacity : 0)
    focusPolicy: (activeFocus || (tabs && tabs.entry === root)) ? Qt.StrongFocus : Qt.ClickFocus
    Accessible.role: Accessible.PageTab
    onClicked: if (tabs)
        tabs.select(value)
    Keys.onPressed: event => {
        if (tabs && tabs.navigate(root, event.key))
            event.accepted = true;
    }
    Accessible.selected: selected
    Accessible.selectable: true
    horizontalPadding: font.pixelSize * 1.1
    implicitHeight: implicitContentHeight + font.pixelSize * 1.1
    Component.onCompleted: if (!tabs)
        console.warn("PlasmaTab requires PlasmaTabs")
}
