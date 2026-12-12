import QtQuick
import QtTest
import QtMultimedia
import Crux.Plasma 1.0

TestCase {
    id: tc
    name: "Field"
    width: 400
    height: 300
    visible: true
    when: windowShown
    Component {
        id: provider
        PlasmaProvider {
            anchors.fill: parent
            theme: "dark"
            quality: 1
            formIn: false
            Plasma {
                width: 120
                height: 80
                x: 140
                y: 110
                lean: 0
            }
        }
    }
    Rectangle {
        id: source
        width: 400
        height: 300
        color: "red"
        Rectangle {
            width: 400
            height: 150
            y: 150
            color: "blue"
        }
    }
    property var field
    function init() {
        field = createTemporaryObject(provider, tc);
        tryVerify(() => field.supported && field.diagnostics.passes === 24);
    }
    function pixel(x, y) {
        let img = grabImage(tc);
        return img.pixel(Math.floor(img.width * x / width), Math.floor(img.height * y / height));
    }
    function test_graph() {
        compare(field.diagnostics.width, 400);
        field.backgroundBlur = 8;
        tryVerify(() => field.diagnostics.passes === 32);
        field.backgroundBlur = 0;
        field.tintOpacity = .1;
        field.frost = .3;
        tryVerify(() => field.diagnostics.passes === 42);
        field.maxSurfaces = 8;
        tryVerify(() => field.diagnostics.budget === 8);
        field.maxPixels = 30000;
        tryVerify(() => field.diagnostics.width === 200);
        compare(field.diagnostics.height, 150);
        field.maxSurfaces = 10000;
        tryVerify(() => !field.supported);
        verify(field.renderError.length > 0);
        field.maxSurfaces = 16;
        tryVerify(() => field.supported && field.diagnostics.budget === 16);
    }
    function test_pearl() {
        field.paused = true;
        field.solidBackground = true;
        field.backgroundColor = "black";
        field.rimColor = "pearl";
        field.rimWidth = 1.4;
        field.shimmer = field.highlight = field.edgeLine = field.glow = 0;
        field.pearlTint = "#ff0000";
        field.pearlescence = 0;
        field.snapshot(0);
        tryVerify(() => pixel(200, 111).r > pixel(200, 111).g + .12);
        field.pearlescence = .3;
        field.snapshot(0);
        tryVerify(() => pixel(200, 111).g > pixel(200, 111).r + .06);
        verify(pixel(200, 188).b > pixel(200, 188).g);
        field.rim = 0;
        field.snapshot(0);
        tryVerify(() => pixel(200, 111).g < .1);
        compare(field.diagnostics.passes, 24);
    }
    function test_images() {
        for (let url of [localImage, inlineImage, remoteImage]) {
            field.imageSource = url;
            tryCompare(field, "imageStatus", "ready");
            tryVerify(() => pixel(50, 40).b > .9 && pixel(50, 260).r > .9);
        }
        field.imageSource = remoteImage + "?late";
        field.imageSource = "data:image/png;base64,QUJD";
        tryCompare(field, "imageStatus", "error");
        field.imageSource = remoteImage + "?destroy";
        field.destroy();
        wait(50);
    }
    function test_video() {
        fixtures.video(field.videoSink, "red");
        tryCompare(field, "imageStatus", "video");
        tryVerify(() => pixel(60, 40).r > .98);
        fixtures.video(field.videoSink, "lime");
        tryVerify(() => pixel(60, 40).g > .98);
        fixtures.clear(field.videoSink);
        tryCompare(field, "imageStatus", "empty");
    }
    function test_item() {
        field.sourceItem = source;
        tryVerify(() => field.diagnostics.source);
        wait(100);
        tryVerify(() => pixel(50, 40).b > .9 && pixel(50, 260).r > .9);
        source.color = "lime";
        tryVerify(() => pixel(50, 260).g > .9);
        source.color = "red";
        field.sourceItem = field.canvasItem;
        compare(field.inputItem, null);
        field.sourceItem = tc;
        compare(field.inputItem, null);
    }
    function test_overlay() {
        field.solidBackground = true;
        field.backgroundColor = "lime";
        let second = createTemporaryObject(provider, tc, {
            ground: "clear",
            sourceItem: field.canvasItem,
            canvas: false
        });
        let target = Qt.createQmlObject('import QtQuick; import Crux.Plasma 1.0; PlasmaCanvas {anchors.fill:parent}', second);
        compare(second.canvasTarget, target);
        tryVerify(() => second.diagnostics.source);
        wait(100);
        verify(pixel(20, 20).g > .85);
        verify(pixel(200, 150).g > .6);
        field.sourceItem = second.canvasItem;
        compare(field.inputItem, null);
        compare(second.inputItem, null);
        target.destroy();
    }
    function test_restore() {
        field.imageSource = localImage;
        tryVerify(() => pixel(50, 40).b > .9);
        let w = tc.Window.window;
        fixtures.recycle(w);
        wait(80);
        w.show();
        tryVerify(() => w.visible && field.supported && pixel(50, 40).b > .9);
        field.maxSurfaces = 9;
        tryVerify(() => field.diagnostics.budget === 9);
    }
    function test_cycles() {
        for (let i = 0; i < 20; i++) {
            let other = createTemporaryObject(provider, tc, {
                sourceItem: field.canvasItem,
                material: field.materialNames[i % 7],
                maxSurfaces: 4 + i % 3
            });
            tryVerify(() => other.supported && other.diagnostics.source && other.diagnostics.surfaces === 1);
            other.sourceItem = null;
            other.imageSource = localImage;
            tryVerify(() => other.imageStatus === "ready" && !other.diagnostics.source);
            other.destroy();
            wait(1);
        }
        verify(field.supported);
    }
}
