import QtQuick

Loader {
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
    active: !!tabs && tabs.value === value
    visible: active
    activeFocusOnTab: active
    Accessible.role: Accessible.Pane
    Accessible.name: tabs ? (tabs.tabs.find(t => t.value === value) || {}).text || value : value
}
