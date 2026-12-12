import QtQuick
import "moods.js" as Mood

Item {
    id: root
    default property alias content: contentRoot.data
    readonly property bool isPlasmaProvider: true
    property var mood: "tidal"
    property PlasmaStyle style: PlasmaStyle {}
    property string theme: "auto"
    property real radius: 26
    property real blend: resolvedMood.blend
    property real viscosity: .5
    property real stretch: 1
    property real flow: 0
    property color tint: "#ffffff"
    property real tintOpacity: 0 // Item.opacity is reserved for scene composition
    property real frost: 0
    property real elevation: .35
    property real smoothness: 1
    property real refraction: 1
    property real dispersion: 1
    property real rim: 1
    property string rimColor: "iridescent"
    property real rimWidth: 1
    property color pearlTint: "#9ff3e4"
    property real pearlescence: .30
    property real highlight: 1
    property real edgeLine: 1
    property real shimmer: 1
    property real shimmerSpeed: 1
    property real glow: 1
    property real wash: 1
    property real grain: 1
    property real backgroundBlur: 0
    property string ground: "field"
    property url imageSource: ""
    property Item sourceItem: null
    property bool canvas: true
    property Item canvasTarget: null
    property alias canvasItem: field
    property color backgroundColor: "transparent"
    property bool solidBackground: false
    property alias videoSink: field.videoSink
    property string material: "plasma"
    property var lightDir: [-.42, -.62, .66]
    property real roughness: .28
    property real anisotropy: 0
    property real edge: 0
    property real edgeScale: .01
    property real edgeSharpness: 0
    property real thickness: 18
    property real tension: 0
    property bool pointerDrop: true
    property bool pointerPull: true
    property bool ambientDrops: false
    property int grid: 24
    property real magnet: 40
    property real quality: 1.25
    property real maxPixels: 2600000
    property int maxSurfaces: 16
    property bool formIn: true
    property bool formOut: false
    property real formSpeed: 1
    property bool reducedMotion: field.systemReducedMotion
    readonly property bool supported: GraphicsInfo.api === GraphicsInfo.OpenGL && field.renderError === "" && (canvas || canvasTarget !== null)
    readonly property alias renderError: field.renderError
    readonly property alias imageStatus: field.imageStatus
    readonly property alias diagnostics: field.diagnostics
    property Flickable scrollView: null
    property bool freezeOnScroll: false
    readonly property real scrollY: scrollView ? scrollView.contentY - scrollView.originY : 0
    property real pinnedY: 0
    property bool frozen: false
    readonly property real runway: frozen ? height : 0
    property real targetX: width / 2
    property real targetY: height / 2
    property int serial: 0
    function updateScroll() {
        if (freezeOnScroll && scrollView && scrollView.moving && !paused) {
            if (!frozen || Math.abs(scrollY - pinnedY) >= height) {
                pinnedY = scrollY;
                frozen = true;
                snapshot(0);
            }
        } else if (frozen) {
            frozen = false;
            snapshot(0);
        }
    }
    onScrollViewChanged: updateScroll()
    onPausedChanged: updateScroll()
    onVisibleChanged: if (!visible)
        frozen = false
    onScrollYChanged: updateScroll()
    onFreezeOnScrollChanged: updateScroll()
    onHeightChanged: frozen = false
    onWidthChanged: frozen = false
    onReducedMotionChanged: if (reducedMotion) {
        ghosts = [];
        energy = 0;
        pulses = [[0, 0, -99, 0], [0, 0, -99, 0], [0, 0, -99, 0], [0, 0, -99, 0]];
    }
    function validSource(item) {
        if (!item || item.Window.window !== root.Window.window)
            return false;
        let visited = [root];
        while (item) {
            if (item === field || item === root)
                return false;
            for (let p = field; p; p = p.parent)
                if (p === item)
                    return false;
            let owner = item.plasmaOwner || (item.isPlasmaProvider ? item : null);
            if (!owner)
                break;
            if (visited.indexOf(owner) >= 0)
                return false;
            visited.push(owner);
            item = owner.sourceItem;
        }
        return true;
    }
    readonly property Item inputItem: validSource(sourceItem) ? sourceItem : null
    property bool paused: false
    property real fieldZ: -1
    property real time: 0
    property real energy: 0
    property real mouseX: width / 2
    property real mouseY: height / 2
    property real mouseAmt: 0
    property var pulses: [[0, 0, -99, 0], [0, 0, -99, 0], [0, 0, -99, 0], [0, 0, -99, 0]]
    property int pulseIndex: 0
    property var surfaces: []
    property var ghosts: []
    readonly property var resolvedMood: typeof mood === "string" ? Mood.resolveMood(mood) : mood
    readonly property var spring: {
        let v = Math.min(1, Math.max(0, viscosity));
        let sk = v < .5 ? 1.6 - 1.2 * v : 1 - 1.1 * (v - .5);
        let dk = v < .5 ? .6 + .8 * v : 1 + 1.6 * (v - .5);
        return {
            stiffness: resolvedMood.spring.stiffness * sk,
            damping: resolvedMood.spring.damping * dk * Math.sqrt(sk)
        };
    }
    readonly property var materialNames: ["plasma", "crystal", "metal", "mercury", "wood", "stone", "cloud"]
    property var liveColors: []
    property real liveBlend: blend
    function register(s) {
        if (surfaces.indexOf(s) < 0) {
            s.order = ++serial;
            surfaces = surfaces.concat([s]);
        }
    }
    function unregister(s, ghost) {
        surfaces = surfaces.filter(x => x !== s);
        if (ghost && ghost.form > .05) {
            ghost.order = s.order;
            ghost.fuse = false;
            ghosts = ghosts.concat([ghost]);
        }
    }
    function pulse(x, y, strength) {
        if (reducedMotion)
            return;
        let a = pulses.slice();
        a[pulseIndex] = [x, y, time, strength === undefined ? 1 : strength];
        pulses = a;
        pulseIndex = (pulseIndex + 1) % 4;
        let strengthValue = strength === undefined ? 1 : strength;
        for (let surface of surfaces) {
            let b = surface.baseBox();
            let dist = Math.hypot(b.l + surface.ox + surface.lx + b.w / 2 - x, b.t + surface.oy + surface.ly + b.h / 2 - y);
            surface.pulseAt = time + dist / 520;
            surface.pulseStrength = strengthValue;
        }
        bump(.9 * strengthValue);
    }
    function bump(v) {
        energy = Math.max(energy, Math.min(1, Math.max(0, v)));
    }
    function snapshot(dt) {
        if (width <= 0 || height <= 0)
            return;
        dt = Math.min(.05, Math.max(0, dt));
        time += dt * (reducedMotion ? .4 : 1);
        energy *= Math.exp(-dt * 1.2);
        if (hover.hovered) {
            targetX = hover.point.position.x;
            targetY = hover.point.position.y;
        }
        mouseX += (targetX - mouseX) * .18;
        mouseY += (targetY - mouseY) * .18;
        mouseAmt += ((hover.hovered ? 1 : 0) - mouseAmt) * Math.min(1, dt * 4);
        let cols = resolvedMood.colors.map(c => Mood.hexToRgb(c)), ce = 1 - Math.exp(-dt * 2);
        if (liveColors.length !== 3)
            liveColors = cols;
        else
            liveColors = liveColors.map((c, i) => c.map((v, j) => v + (cols[i][j] - v) * ce));
        liveBlend += (blend - liveBlend) * ce;
        let ss = [];
        for (let s of surfaces) {
            if (!s)
                continue;
            s.advance(dt);
            let b = s.baseBox();
            let l = b.l + s.ox + s.lx, t = b.t + s.oy + s.ly;
            if (!s.visible || s.width <= 0 || s.height <= 0 || l > width + 80 || l + b.w < -80 || t > height + runway + 80 || t + b.h < -80 - runway) {
                s.edges = [];
                continue;
            }
            ss.push(s);
        }
        let boxes = ss.map(s => s.layoutBox());
        for (let i = 0; i < ss.length; i++)
            ss[i].step(dt, boxes, i, ss);
        let data = ss.map(s => s.renderBox());
        let sp = Math.max(.1, Math.min(10, formSpeed || 1)), k = 680 * sp * sp, c = 52 * sp, steps = Math.max(1, Math.ceil(dt * sp / .016)), h = dt / steps;
        let g = [];
        for (let r of ghosts) {
            for (let i = 0; i < steps; i++) {
                r.formV += (k * 2.56 * (-r.form) - c * 1.6 * r.formV) * h;
                r.form += r.formV * h;
            }
            if (r.form >= .02) {
                g.push(r);
                data.push(r);
            }
        }
        ghosts = g;
        data.sort((a, b) => a.order - b.order);
        field.surfaces = runway ? data.map(r => Object.assign({}, r, {
                t: r.t + runway
            })) : data;
        field.settings = {
            time: time,
            blend: liveBlend,
            energy: energy,
            light: theme === "light" || (theme === "auto" && systemPalette.window.hslLightness > .5),
            mouseX: mouseX,
            mouseY: mouseY + runway,
            mouseAmt: mouseAmt,
            scroll: freezeOnScroll ? scrollY - runway : scrollY * .25,
            runway: runway,
            pulses: pulses.map(a => [a[0], a[1] + runway, a[2], a[3]]),
            colorA: liveColors[0],
            colorB: liveColors[1],
            colorC: liveColors[2],
            viscosity: viscosity,
            flow: flow,
            quality: quality,
            maxPixels: maxPixels,
            maxSurfaces: maxSurfaces,
            material: Math.max(0, materialNames.indexOf(material)),
            pointerDrop: pointerDrop && !reducedMotion,
            pointerPull: pointerPull,
            ambientDrops: ambientDrops,
            reducedMotion: reducedMotion,
            refraction: refraction,
            dispersion: dispersion,
            rim: rim,
            rimColor: rimColor,
            rimWidth: rimWidth,
            pearlTint: String(pearlTint),
            pearlescence: Math.max(0, Math.min(1, pearlescence)),
            highlight: highlight,
            edgeLine: edgeLine,
            shimmer: shimmer,
            shimmerSpeed: shimmerSpeed,
            glow: glow,
            wash: wash,
            grain: grain,
            backgroundBlur: backgroundBlur,
            solidBackground: solidBackground,
            backgroundColor: String(backgroundColor),
            clear: ground === "clear",
            lightDir: lightDir,
            roughness: roughness,
            anisotropy: anisotropy,
            edge: edge,
            edgeScale: edgeScale,
            edgeSharpness: edgeSharpness,
            thickness: thickness,
            tension: tension,
            smoothness: smoothness
        };
    }
    data: [
        SystemPalette {
            id: systemPalette
        },
        Connections {
            target: root.scrollView
            function onMovingChanged() {
                root.updateScroll();
            }
        },
        Item {
            width: 1
            height: 1
            clip: true
            ShaderEffectSource {
                id: textureSource
                width: sourceItem ? sourceItem.width : 0
                height: sourceItem ? sourceItem.height : 0
                // Qt preprocesses dynamic layers only for visible scene nodes.
                // Clip the presentation quad while retaining the actual live source.
                x: -width
                textureMirroring: ShaderEffectSource.NoMirroring
                visible: sourceItem !== null
                sourceItem: root.inputItem && !root.inputItem.plasmaOwner ? root.inputItem : null
                live: true
            }
        },
        Item {
            id: viewport
            parent: root.canvasTarget || root
            anchors.fill: parent
            clip: root.frozen
            z: root.fieldZ
            NativeField {
                id: field
                readonly property var plasmaOwner: root
                width: parent.width
                height: parent.height + root.runway * 2
                y: root.frozen ? root.pinnedY - root.scrollY - root.runway : 0
                visible: (root.canvas || root.canvasTarget !== null) && GraphicsInfo.api === GraphicsInfo.OpenGL
                imageSource: root.imageSource
                sourceItem: root.inputItem ? (root.inputItem.plasmaOwner ? root.inputItem : textureSource) : null
            }
        },
        Item {
            id: contentRoot
            anchors.fill: parent
        },
        HoverHandler {
            id: hover
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
        },
        FrameAnimation {
            running: root.visible && !root.paused && !root.frozen && root.Window.window !== null && root.Window.window.visible
            onTriggered: root.snapshot(frameTime)
        }
    ]
    Component.onCompleted: snapshot(0)
}
