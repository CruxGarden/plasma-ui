import QtQuick
import QtTest
import Crux.Plasma 1.0
import "../generated/spring.js" as Spring
import "../generated/snap.js" as Snap

TestCase {
    name: "UpstreamMath"
    width: 500
    height: 400
    visible: true
    PlasmaProvider {
        id: field
        anchors.fill: parent
        paused: true
        reducedMotion: false
        Plasma {
            id: panel
            width: 120
            height: 40
            snap: false
        }
    }
    function test_gap() {
        compare(Snap.boxGap({
            l: 0,
            t: 0,
            w: 100,
            h: 100
        }, {
            l: 130,
            t: 0,
            w: 100,
            h: 100
        }), 30);
        verify(Snap.boxGap({
            l: 0,
            t: 0,
            w: 100,
            h: 100
        }, {
            l: 50,
            t: 0,
            w: 100,
            h: 100
        }) < 0);
    }
    function test_trajectory() {
        for (let dt of [1000 / 60, 1000 / 120, 80]) {
            let v = Spring.springValue(0);
            Spring.animateSpring(v, 100, {
                stiffness: 170,
                damping: 16,
                velocity: 200
            });
            panel.ox = 0;
            panel.settle(100, 0, 200, 0);
            for (let i = 0; i < 300; i++) {
                Spring.advance(dt);
                field.snapshot(dt / 1000);
                fuzzyCompare(panel.ox, v.get(), 1e-7);
            }
            compare(v.get(), 100);
        }
    }
    function test_spring() {
        function peak(k, d, to, v) {
            let p = 0, s = Spring.springValue(0);
            s.on(x => p = Math.max(p, x));
            Spring.animateSpring(s, to, {
                stiffness: k,
                damping: d,
                velocity: v
            });
            for (let i = 0; i < 300; i++)
                Spring.advance(16);
            compare(s.get(), to);
            return p;
        }
        verify(peak(300, 8, 100, 0) > 101);
        verify(peak(120, 40, 100, 0) <= 100.01);
        verify(peak(170, 16, 10, 2000) > 40);
        let s = Spring.springValue(0), handle = Spring.animateSpring(s, 100, {
            stiffness: 170,
            damping: 16
        });
        for (let i = 0; i < 5; i++)
            Spring.advance(16);
        handle.stop();
        let mid = s.get();
        Spring.advance(100);
        compare(s.get(), mid);
        verify(mid > 0 && mid < 100);
    }
    function test_velocity() {
        let v = Spring.springValue(0);
        Spring.advance(1000);
        v.set(10);
        Spring.advance(16);
        v.set(26);
        fuzzyCompare(v.getVelocity(), 1000, 1);
        Spring.advance(200);
        compare(v.getVelocity(), 0);
        for (let i = 0; i < 4; i++) {
            v.set(i * 32 + 10);
            v.set(i * 32 + 20);
            v.set(i * 32 + 32);
            Spring.advance(16);
        }
        verify(v.getVelocity() > 1500 && v.getVelocity() < 2500);
        Spring.advance(5000);
        v.set(50);
        v.set(60);
        v.set(70);
        compare(v.getVelocity(), 0);
    }
}
