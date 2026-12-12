import QtQuick

Item {
    id: root
    property var provider: {
        let p = parent;
        while (p) {
            if (p.isPlasmaProvider === true)
                return p;
            p = p.parent;
        }
        return null;
    }
    Component.onCompleted: {
        if (provider)
            provider.canvasTarget = root;
        else
            console.warn("PlasmaCanvas requires a provider");
    }
    Component.onDestruction: if (provider && provider.canvasTarget === root)
        provider.canvasTarget = null
}
