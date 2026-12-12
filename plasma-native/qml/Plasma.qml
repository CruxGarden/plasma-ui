import QtQuick
import "snap.js" as Snap
import "velocity.js" as Velocity

Item {
    id: root
    default property alias content: contentBox.data
    readonly property var style: provider ? provider.style : defaults
    property var provider: findProvider()
    property real radius: provider ? provider.radius : 26
    property real lean: 10
    property color tint: provider ? provider.tint : "white"
    property real tintOpacity: provider ? provider.tintOpacity : 0
    property real frost: provider ? provider.frost : 0
    property real elevation: provider ? provider.elevation : .35
    property bool fuse: true
    property bool draggable: false
    property bool snap: true
    property string group: ""
    property Item bounds: null
    property real padding: 0
    property var offset: null
    property point defaultOffset: Qt.point(0, 0)
    property bool formIn: provider ? provider.formIn : true
    property bool formOut: provider ? provider.formOut : false
    property bool dragging: false
    property bool joined: false
    property var joinedSides: ({
            top: false,
            right: false,
            bottom: false,
            left: false
        })
    property real form: 1
    property real formV: 0
    property bool forming: false
    property bool revealAfterForm: false
    property real ox: 0
    property real oy: 0
    property real destX: 0
    property real destY: 0
    property real vx: 0
    property real vy: 0
    property real lx: 0
    property real ly: 0
    property real elevNow: elevation
    property real pulseAt: -99
    property real pulseStrength: 1
    property real pulseScale: 1
    property var edges: []
    property var edgeV: [0, 0, 0, 0]
    property var lastDrawn: null
    property var motionX: null
    property var motionY: null
    property bool ready: false
    property int order: 0
    readonly property alias contentItem: contentBox
    property bool showFocus: draggable && activeFocus
    signal dragStarted
    signal dragEnded(point targetOffset)
    signal joinChanged(bool isJoined)
    signal formingStarted
    signal formed
    activeFocusOnTab: draggable
    function findProvider() {
        let p = parent;
        while (p) {
            if (p.isPlasmaProvider === true)
                return p;
            p = p.parent;
        }
        return null;
    }
    function baseBox() {
        let p = mapToItem(provider, 0, 0);
        return {
            l: p.x,
            t: p.y,
            w: width,
            h: height
        };
    }
    function layoutBox() {
        let b = baseBox();
        b.l += destX;
        b.t += destY;
        return b;
    }
    function boundsBox() {
        let b = bounds || provider, p = b.mapToItem(provider, 0, 0);
        return {
            l: p.x,
            t: p.y,
            w: b.width,
            h: b.height
        };
    }
    function constrain(x, y, bb, b) {
        function clamp(v, a, z) {
            return Math.min(Math.max(v, a - 40), Math.max(a - 40, z + 40));
        }
        return Qt.point(clamp(x, bb.l - b.l, bb.l + bb.w - width - b.l), clamp(y, bb.t - b.t, bb.t + bb.h - height - b.t));
    }
    function settle(x, y, ivx, ivy) {
        if (!provider)
            return;
        let b = baseBox();
        if (snap) {
            let others = provider.surfaces.filter(s => s !== root && s.fuse && s.group === group && s.visible).map(s => s.layoutBox());
            let r = Snap.snapBox({
                l: b.l + x,
                t: b.t + y,
                w: width,
                h: height
            }, others, {
                grid: provider.grid,
                magnet: provider.magnet,
                bounds: boundsBox(),
                inset: bounds ? 0 : 8
            });
            x = r.l - b.l;
            y = r.t - b.t;
        }
        destX = x;
        destY = y;
        vx = ivx || 0;
        vy = ivy || 0;
        dragEnded(Qt.point(x, y));
    }
    function sample() {
        motionX.set(ox);
        motionY.set(oy);
    }
    function velocity() {
        return [motionX.getVelocity(), motionY.getVelocity()];
    }
    function pulse(strength) {
        if (!provider || provider.reducedMotion)
            return;
        pulseAt = provider.time;
        pulseStrength = strength === undefined ? 1 : strength;
        let b = baseBox();
        provider.pulse(b.l + ox + width / 2, b.t + oy + height / 2, pulseStrength);
    }
    function advance(dt) {
        let p = provider;
        if (!dragging) {
            if (p.reducedMotion) {
                ox = destX;
                oy = destY;
                vx = vy = 0;
            } else {
                let k = p.spring.stiffness, d = p.spring.damping;
                let steps = Math.max(1, Math.ceil(dt * 240)), h = dt / steps;
                for (let i = 0; i < steps; i++) {
                    vx += (k * (destX - ox) - d * vx) * h;
                    ox += vx * h;
                    vy += (k * (destY - oy) - d * vy) * h;
                    oy += vy * h;
                }
                if (Math.abs(vx) < 1 && Math.abs(destX - ox) < .05) {
                    ox = destX;
                    vx = 0;
                }
                if (Math.abs(vy) < 1 && Math.abs(destY - oy) < .05) {
                    oy = destY;
                    vy = 0;
                }
            }
        }
        let sp = Math.max(.1, Math.min(10, p.formSpeed || 1)), k = 680 * sp * sp, c = 52 * sp, n = Math.max(1, Math.ceil(dt * sp / .016)), h = dt / n;
        if (p.reducedMotion)
            form = 1;
        else
            for (let i = 0; i < n; i++) {
                formV += (k * (1 - form) - c * formV) * h;
                form += formV * h;
            }
        if (forming && form > .985) {
            forming = false;
            formed();
        }
    }
    function step(dt, boxes, index, all) {
        let p = provider, a = boxes[index], sides = {
            top: false,
            right: false,
            bottom: false,
            left: false
        }, gap = Math.max(1.5, p.liveBlend * .5);
        for (let j = 0; j < boxes.length; j++) {
            if (j === index || !fuse || !all[j].fuse)
                continue;
            let b = boxes[j], overX = b.l < a.l + a.w - 1 && b.l + b.w > a.l + 1, overY = b.t < a.t + a.h - 1 && b.t + b.h > a.t + 1;
            if (overX) {
                if (a.t - (b.t + b.h) < gap && b.t < a.t)
                    sides.top = true;
                if (b.t - (a.t + a.h) < gap && b.t + b.h > a.t + a.h)
                    sides.bottom = true;
            }
            if (overY) {
                if (a.l - (b.l + b.w) < gap && b.l < a.l)
                    sides.left = true;
                if (b.l - (a.l + a.w) < gap && b.l + b.w > a.l + a.w)
                    sides.right = true;
            }
        }
        let jn = sides.top || sides.right || sides.bottom || sides.left;
        if (jn !== joined) {
            joined = jn;
            joinChanged(jn);
        }
        if (JSON.stringify(sides) !== JSON.stringify(joinedSides))
            joinedSides = sides;
        let v = Math.min(1, Math.max(0, p.viscosity)), st = Math.max(0, p.stretch);
        let tx = 0, ty = 0;
        if (lean > 0 && !joined && !dragging && !p.reducedMotion) {
            let dx = p.targetX - (a.l + a.w / 2), dy = p.targetY - (a.t + a.h / 2), pull = Math.exp(-(dx * dx + dy * dy) / 120000) * lean * p.mouseAmt, len = Math.hypot(dx, dy) || 1;
            tx = dx / len * pull;
            ty = dy / len * pull;
        }
        let le = 1 - Math.exp(-dt * 3);
        lx += (tx - lx) * le;
        ly += (ty - ly) * le;
        if (Math.abs(tx - lx) < .05 && Math.abs(ty - ly) < .05) {
            lx = tx;
            ly = ty;
        }
        let u = (p.time - pulseAt) / .36;
        pulseScale = u >= 0 && u <= 1 && !p.reducedMotion ? 1 + .04 * pulseStrength * Math.sin(Math.PI * u) : 1;
        let base = baseBox(), l = base.l + ox + lx - (pulseScale - 1) * width / 2, t = base.t + oy + ly + p.scrollY - (pulseScale - 1) * height / 2, tgt = [l, t, l + width * pulseScale, t + height * pulseScale], e = edges.slice(), ev = edgeV.slice();
        let stiff = (900 - 810 * v) / Math.max(st * st, 1e-4), zeta = .28 + .87 * v, damp = 2 * zeta * Math.sqrt(stiff), hm = .2 / Math.sqrt(Math.max(stiff, 1e-6)), steps = Math.min(240, Math.max(Math.ceil(dt * 120), Math.ceil(dt / hm), 1)), step = dt / steps;
        if (e.length !== 4 || st < .01 || p.reducedMotion) {
            e = tgt.slice();
            ev = [0, 0, 0, 0];
        } else {
            for (let i = 0; i < steps; i++)
                for (let j = 0; j < 4; j++) {
                    ev[j] += (stiff * (tgt[j] - e[j]) - damp * ev[j]) * step;
                    e[j] += ev[j] * step;
                }
            for (let j = 0; j < 4; j++)
                if (Math.abs(tgt[j] - e[j]) < .02 && Math.abs(ev[j]) < .05) {
                    e[j] = tgt[j];
                    ev[j] = 0;
                }
        }
        edges = e;
        edgeV = ev;
        let dl = Math.min(tgt[0], e[0]), dtp = Math.min(tgt[1], e[1]);
        let el = Math.min(1, Math.max(0, elevation + (dragging ? .35 : 0)));
        elevNow += (el - elevNow) * .12;
        lastDrawn = {
            order: order,
            l: dl,
            t: dtp - p.scrollY,
            w: Math.max(tgt[2], e[2]) - dl,
            h: Math.max(tgt[3], e[3]) - dtp,
            radius: radius,
            tint: String(tint),
            opacity: tintOpacity,
            frost: frost,
            elevation: elevNow,
            fuse: fuse,
            form: form,
            formV: formV
        };
    }
    function renderBox() {
        if (lastDrawn)
            return lastDrawn;
        let b = layoutBox();
        return Object.assign(b, {
            radius: radius,
            tint: String(tint),
            opacity: tintOpacity,
            frost: frost,
            elevation: elevation,
            fuse: fuse,
            form: form
        });
    }
    onOffsetChanged: if (ready && offset !== null && (offset.x !== destX || offset.y !== destY)) {
        destX = offset.x;
        destY = offset.y;
        vx = vy = 0;
    }
    property var registeredWith: null
    onProviderChanged: if (ready && registeredWith !== provider) {
        if (registeredWith)
            registeredWith.unregister(root, null);
        registeredWith = provider;
        if (provider)
            provider.register(root);
    }
    Component.onCompleted: {
        if (!provider) {
            console.warn("Plasma requires a PlasmaProvider ancestor or explicit provider");
            return;
        }
        let start = offset || defaultOffset;
        ox = destX = start.x;
        oy = destY = start.y;
        form = formIn && !provider.reducedMotion ? 0 : 1;
        forming = form === 0;
        provider.register(root);
        registeredWith = provider;
        ready = true;
        if (forming)
            formingStarted();
        else
            formed();
    }
    Component.onDestruction: {
        if (provider && ready) {
            provider.unregister(root, formOut && !provider.reducedMotion ? lastDrawn : null);
        }
    }
    Keys.onPressed: event => {
        if (!draggable || !provider || !activeFocus)
            return;
        let g = provider.grid || 24, x = destX, y = destY;
        if (event.key === Qt.Key_Left)
            x -= g;
        else if (event.key === Qt.Key_Right)
            x += g;
        else if (event.key === Qt.Key_Up)
            y -= g;
        else if (event.key === Qt.Key_Down)
            y += g;
        else
            return;
        settle(x, y, 0, 0);
        event.accepted = true;
    }
    data: [
        PlasmaStyle {
            id: defaults
        },
        Item {
            id: body
            x: root.ox + root.lx
            y: root.oy + root.ly
            width: root.width
            height: root.height
            scale: root.pulseScale
            Rectangle {
                anchors.fill: parent
                visible: !root.provider || !root.provider.supported
                radius: root.radius
                color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, Math.min(1, Math.max(0, root.tintOpacity)) * root.style.fallbackTintStrength)
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop {
                            position: 0
                            color: root.style.fallbackTop
                        }
                        GradientStop {
                            position: 1
                            color: root.style.fallbackBottom
                        }
                    }
                }
                border.color: root.style.fallbackBorder
            }
            PlasmaFocus {
                shown: root.showFocus
                radius: root.radius
                style: root.style
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.draggable && !!root.provider
                preventStealing: true
                property point start
                property point startOffset
                property var limits
                property var base
                onPressed: mouse => {
                    root.forceActiveFocus();
                    limits = root.boundsBox();
                    base = root.baseBox();
                    start = mapToItem(root.provider, mouse.x, mouse.y);
                    startOffset = Qt.point(root.ox, root.oy);
                    root.destX = root.ox;
                    root.destY = root.oy;
                    root.vx = root.vy = 0;
                    root.dragging = true;
                    root.motionX = Velocity.springValue(root.ox);
                    root.motionY = Velocity.springValue(root.oy);
                    root.dragStarted();
                }
                onPositionChanged: mouse => {
                    if (!pressed)
                        return;
                    let now = mapToItem(root.provider, mouse.x, mouse.y), q = root.constrain(startOffset.x + now.x - start.x, startOffset.y + now.y - start.y, limits, base);
                    root.ox = root.destX = q.x;
                    root.oy = root.destY = q.y;
                    root.sample();
                    let v = root.velocity();
                    root.provider.bump(Math.hypot(v[0], v[1]) / 1800);
                }
                function finish() {
                    if (!root.dragging)
                        return;
                    root.dragging = false;
                    let v = root.velocity();
                    root.settle(root.ox + v[0] * .15, root.oy + v[1] * .15, v[0], v[1]);
                }
                onReleased: finish()
                onCanceled: finish()
            }
            Item {
                id: contentBox
                anchors.fill: parent
                PaddingTransition on anchors.leftMargin {}
                PaddingTransition on anchors.rightMargin {}
                PaddingTransition on anchors.topMargin {}
                PaddingTransition on anchors.bottomMargin {}
                anchors.leftMargin: root.padding * (root.joinedSides.left ? .5 : 1)
                anchors.rightMargin: root.padding * (root.joinedSides.right ? .5 : 1)
                anchors.topMargin: root.padding * (root.joinedSides.top ? .5 : 1)
                anchors.bottomMargin: root.padding * (root.joinedSides.bottom ? .5 : 1)
                opacity: root.forming && root.revealAfterForm ? 0 : 1
                Behavior on opacity {
                    NumberAnimation {
                        duration: root.provider && root.provider.reducedMotion ? 0 : root.style.revealDuration
                    }
                }
            }
        }
    ]
    component PaddingTransition: Behavior {
        enabled: root.ready && root.provider && !root.provider.reducedMotion
        NumberAnimation {
            duration: root.style.paddingDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [.25, .1, .25, 1, 1, 1]
        }
    }
}
