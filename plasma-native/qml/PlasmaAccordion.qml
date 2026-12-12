import QtQuick

Column {
    id: root
    readonly property bool isPlasmaAccordion: true
    property string type: "single"
    property var controlledValue: undefined
    property var current: defaultValue.slice()
    readonly property var value: controlledValue === undefined ? current : controlledValue
    property var defaultValue: []
    property var items: []
    signal selected(var value)
    spacing: 0
    function toggle(v) {
        let next = value.indexOf(v) >= 0 ? value.filter(x => x !== v) : type === "single" ? [v] : value.concat([v]);
        if (controlledValue === undefined)
            current = next;
        selected(next);
    }
    function register(item) {
        items = items.concat([item]);
    }
    function unregister(item) {
        items = items.filter(x => x !== item);
    }
    function navigate(item, key) {
        let a = items.filter(x => x.enabled && x.visible).sort((a, b) => Array.from(children).indexOf(a) - Array.from(children).indexOf(b)), i = a.indexOf(item), n = -1;
        if (key === Qt.Key_Up)
            n = (i + a.length - 1) % a.length;
        else if (key === Qt.Key_Down)
            n = (i + 1) % a.length;
        else if (key === Qt.Key_Home)
            n = 0;
        else if (key === Qt.Key_End)
            n = a.length - 1;
        if (n < 0 || !a[n])
            return false;
        a[n].focusHeader();
        return true;
    }
}
