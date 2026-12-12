import QtQuick

Grid {
    id: root
    readonly property var tabs: {
        let p = parent;
        while (p) {
            if (p.isPlasmaTabs === true)
                return p;
            p = p.parent;
        }
        return null;
    }
    columns: tabs && tabs.orientation === "vertical" ? 1 : Math.max(1, visibleChildren.length)
    spacing: 0
    Accessible.role: Accessible.PageTabList
    Component.onCompleted: if (tabs)
        tabs.list = root
}
