import QtQuick
import QtTest
import Crux.Plasma 1.0

TestCase {
    name: "Motion"
    width: 1000
    height: 800
    visible: true
    when: windowShown
    PlasmaProvider {
        id: field
        anchors.fill: parent
        paused: true
        reducedMotion: false
        formOut: true
    }
    Component {
        id: factory
        Plasma {
            width: 200
            height: 100
            draggable: true
            property var events: []
            onFormingStarted: events.push("forming")
            onFormed: events.push("formed")
        }
    }
    function panel(props) {
        return createTemporaryObject(factory, field, props || {});
    }
    function init() {
        field.reducedMotion = false;
        field.formIn = true;
        field.formSpeed = 1;
        field.mood = "tidal";
        field.liveColors = [];
        field.ghosts = [];
        field.grid = 24;
        field.energy = 0;
    }
    function test_snap() {
        let a = panel(), b = panel({
            x: 100,
            y: 100,
            group: "other"
        });
        a.settle(100, 50, 0, 0);
        compare(a.destX, 96);
        compare(a.destY, 48);
        a.group = "other";
        a.settle(335, 100, 0, 0);
        compare(a.destX, 300);
        compare(a.destY, 100);
        a.settle(300, 112, 0, 0);
        compare(a.destY, 100);
        b.x = 103;
        a.settle(110, 230, 0, 0);
        compare(a.destX, 103);
        b.x = 100;
        a.settle(150, 110, 0, 0);
        verify(a.destX >= 300 || a.destX + 200 <= 100 || a.destY >= 200 || a.destY + 100 <= 100);
        a.settle(990, -20, 0, 0);
        compare(a.destX, 792);
        compare(a.destY, 8);
        a.bounds = field;
        a.settle(990, -20, 0, 0);
        compare(a.destX, 800);
        compare(a.destY, 0);
        a.snap = false;
        a.settle(105, 95, 0, 0);
        compare(a.destX, 105);
    }
    function test_join() {
        field.reducedMotion = true;
        let a = panel({
            padding: 20
        }), b = panel({
            x: 200
        });
        field.snapshot(.016);
        verify(a.joinedSides.right && b.joinedSides.left);
        compare(a.contentItem.width, 170);
        b.fuse = false;
        field.snapshot(.016);
        verify(!a.joined && !b.joined);
        compare(a.contentItem.width, 160);
        b.x = 2000;
        field.snapshot(.016);
        compare(b.edges.length, 0);
        compare(field.canvasItem.surfaces.length, 1);
        b.x = 300;
        field.snapshot(.016);
        compare(b.edges[0], 300);
    }
    function test_form_data() {
        let rows = [];
        for (let speed of [.1, 1, 3, 10])
            for (let ms of [8, 16, 33, 50])
                rows.push({
                    tag: speed + "/" + ms,
                    speed: speed,
                    ms: ms
                });
        return rows;
    }
    function test_form(data) {
        field.formSpeed = data.speed;
        let a = panel();
        compare(a.events.join(","), "forming");
        for (let i = 0; i < Math.ceil(6000 / data.ms); i++) {
            field.snapshot(data.ms / 1000);
            let f = field.canvasItem.surfaces[0].form;
            verify(isFinite(f) && f >= 0 && f <= 1.001);
        }
        verify(a.form > .985);
        compare(a.events.join(","), "forming,formed");
        a.destroy();
        wait(1);
        compare(field.surfaces.length, 0);
        compare(field.ghosts.length, 1);
        for (let i = 0; i < Math.ceil(6000 / data.ms); i++)
            field.snapshot(data.ms / 1000);
        compare(field.ghosts.length, 0);
    }
    function test_reduced() {
        field.reducedMotion = true;
        let a = panel({
            x: 24,
            y: 24
        });
        compare(a.events.join(","), "formed");
        a.forceActiveFocus();
        keyClick(Qt.Key_Right);
        keyClick(Qt.Key_Right);
        field.snapshot(.016);
        compare(a.ox, 48);
        a.pulse();
        compare(field.energy, 0);
        a.offset = Qt.point(123, 45);
        field.snapshot(.016);
        compare(a.ox, 123);
        a.destroy();
        wait(1);
        compare(field.ghosts.length, 0);
    }
    function test_pointer() {
        let a = panel({
            x: 100,
            y: 100
        });
        mousePress(a, 60, 40);
        verify(a.dragging);
        mouseMove(a, 95, 70, 10, Qt.LeftButton);
        compare(a.ox, 35);
        compare(a.oy, 30);
        mouseRelease(a, 95, 70);
        verify(!a.dragging);
    }
    function test_mood() {
        field.mood = {
            colors: ["#08f", "#fff", "#000000"],
            blend: 10,
            spring: {
                stiffness: 170,
                damping: 16
            }
        };
        field.snapshot(0);
        fuzzyCompare(field.liveColors[0][1], 136 / 255, 1e-8);
        field.mood = "ember";
        field.snapshot(.05);
        fuzzyCompare(field.liveColors[0][0], 18 / 255 * (1 - Math.exp(-.1)), 1e-8);
        let a = panel();
        field.pulse(100, 50, .5);
        compare(a.pulseAt, field.time);
        field.snapshot(.05);
        verify(a.pulseScale > 1 && field.energy > 0);
    }

    Flickable {
        id: scroll
        width: 100
        height: 100
        contentHeight: 4000
    }
    function test_scroll() {
        let a = panel({
            y: 100,
            lean: 0
        });
        field.scrollView = scroll;
        field.snapshot(.016);
        scroll.contentY = 24;
        a.y = 76;
        field.snapshot(.016);
        compare(a.lastDrawn.t, 76);
        compare(a.lastDrawn.h, 100);
        field.freezeOnScroll = true;
        field.paused = false;
        scroll.flick(0, -1800);
        tryVerify(() => field.frozen);
        compare(field.runway, field.height);
        scroll.cancelFlick();
        tryVerify(() => !field.frozen);
        field.paused = true;
        field.freezeOnScroll = false;
        field.scrollView = null;
    }
    function test_bounded_stretch() {
        let a = panel();
        for (let v of [0, .5, 1]) {
            field.viscosity = v;
            for (let stretch of [0, .01, .025, 1, 3]) {
                field.stretch = stretch;
                for (let i = 0; i < 30; i++) {
                    a.x = i % 2 ? 200 : 300;
                    field.snapshot(.05);
                    verify(isFinite(a.lastDrawn.w) && a.lastDrawn.w >= 200 && a.lastDrawn.w < 2000);
                }
            }
        }
        field.viscosity = .5;
        field.stretch = 1;
    }
    function test_touchAndCancel() {
        let a = panel({
            x: 100,
            y: 100
        });
        let seq = touchEvent(a);
        seq.press(0, a, 20, 20).commit();
        tryVerify(() => a.dragging);
        seq.move(0, a, 64, 32).commit();
        tryCompare(a, "ox", 44);
        seq.release(0, a, 64, 32).commit();
        tryVerify(() => !a.dragging);
        mousePress(a, 90, 50);
        verify(a.dragging);
        a.visible = false;
        mouseRelease(a, 90, 50);
        verify(!a.dragging);
    }
    Component {
        id: nested
        PlasmaButton {
            text: "Inner"
        }
    }
    function test_nested() {
        let a = panel({
            x: 100,
            y: 100
        });
        let b = createTemporaryObject(nested, a.contentItem);
        mousePress(b);
        verify(b.pressed);
        verify(!a.dragging);
        mouseRelease(b);
    }
}
