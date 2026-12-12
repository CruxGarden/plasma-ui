import QtQuick

Column {
    id: root
    readonly property bool isPlasmaTabs: true
    property string defaultValue: ""
    property var controlledValue: undefined
    property string current: defaultValue
    readonly property string value: controlledValue !== undefined ? controlledValue : current || (entry ? entry.value : "")
    property string orientation: "horizontal"
    readonly property var tabs: list ? Array.from(list.children).filter(t => t.tabs === root && t.enabled && t.visible) : []
    readonly property var entry: tabs.find(t => t.value === (controlledValue !== undefined ? controlledValue : current)) || tabs[0] || null
    property Item list
    signal selected(string value)
    function select(v) {
        if (controlledValue === undefined)
            current = v;
        selected(v);
    }
    function navigate(tab, key) {
        let a = tabs, i = a.indexOf(tab), next = -1;
        if (i < 0)
            return false;
        if (key === Qt.Key_Home)
            next = 0;
        else if (key === Qt.Key_End)
            next = a.length - 1;
        else if (key === (orientation === "vertical" ? Qt.Key_Up : Qt.Key_Left))
            next = (i + a.length - 1) % a.length;
        else if (key === (orientation === "vertical" ? Qt.Key_Down : Qt.Key_Right))
            next = (i + 1) % a.length;
        if (next < 0 || !a[next])
            return false;
        a[next].forceActiveFocus(Qt.TabFocusReason);
        a[next].click();
        return true;
    }
}
