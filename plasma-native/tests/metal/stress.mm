#include "metal_field.h"
#include <QElapsedTimer>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickGraphicsDevice>
#include <QQuickItem>
#include <QQuickRenderControl>
#include <QQuickRenderTarget>
#include <QQuickWindow>
#include <QSGSimpleTextureNode>
#include <QThread>
#include <QtQuick/qsgtexture_platform.h>

// The stress scene contains only the field. The QML model runs its usual
// snapshot loop, and this node presents that field through Qt's Metal backend.
class Canvas final : public QQuickItem {
  id<MTLTexture> image;

public:
  Canvas(QQuickWindow &win, id<MTLTexture> result)
      : QQuickItem(win.contentItem()), image(result) {
    setSize(win.size());
    setFlag(ItemHasContents);
  }
  QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override {
    if (old)
      return old;
    auto texture = QNativeInterface::QSGMetalTexture::fromNative(
        image, window(), QSize(int(image.width), int(image.height)));
    if (!texture)
      qFatal("Metal texture import failed");
    auto node = new QSGSimpleTextureNode;
    node->setTexture(texture);
    node->setOwnsTexture(true);
    node->setTextureCoordinatesTransform(
        QSGSimpleTextureNode::MirrorVertically);
    node->setRect(boundingRect());
    return node;
  }
};

int main(int argc, char **argv) {
  @autoreleasepool {
    QGuiApplication app(argc, argv);
    if (argc != 3)
      return 2;
    auto spec =
        QJsonDocument::fromJson(qgetenv("PLASMA_BENCH")).toVariant().toMap();
    QSize size(spec["width"].toInt(), spec["height"].toInt());
    if (size.isEmpty())
      return 3;
    QQuickWindow::setGraphicsApi(QSGRendererInterface::Metal);
    auto device = MTLCreateSystemDefaultDevice();
    auto queue = [device newCommandQueue];
    if (!queue)
      qFatal("No Metal device");
    MetalField field(device, size);
    auto desc = [MTLTextureDescriptor
        texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
                                     width:size.width() * 2
                                    height:size.height() * 2
                                 mipmapped:NO];
    desc.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
    desc.storageMode = MTLStorageModeShared;
    auto out = [device newTextureWithDescriptor:desc];
    QQuickRenderControl control;
    QQuickWindow win(&control);
    win.resize(size);
    win.setGraphicsDevice(QQuickGraphicsDevice::fromDeviceAndCommandQueue(
        (MTLDevice *)device, (MTLCommandQueue *)queue));
    if (!control.initialize() || !out ||
        win.rendererInterface()->graphicsApi() != QSGRendererInterface::Metal)
      return 4;
    auto target =
        QQuickRenderTarget::fromMetalTexture((MTLTexture *)out, size * 2);
    target.setDevicePixelRatio(2);
    win.setRenderTarget(target);
    Canvas canvas(win, field.result);
    QQmlEngine engine;
    engine.addImportPath(argv[1]);
    QQmlComponent component(&engine, QUrl::fromLocalFile(argv[2]));
    std::unique_ptr<QObject> obj(
        component.createWithInitialProperties({{"spec", spec}}));
    if (!obj) {
      qWarning() << component.errors();
      return 5;
    }
    auto model = obj->property("canvasItem").value<QObject *>();
    if (!model)
      qFatal("No field data");
    int frame = 0;
    NSMutableArray<id<MTLCommandBuffer>> *pending = [NSMutableArray array];
    double gpuSeconds = 0;
    auto draw = [&]() {
      @autoreleasepool {
        if (!QMetaObject::invokeMethod(obj.get(), "tick",
                                       Q_ARG(QVariant, frame++)))
          qFatal("No tick");
        auto cmd = [queue commandBuffer];
        auto rows = model->property("surfaces").toList();
        if (rows.size() != spec["count"].toInt())
          qFatal("Unexpected surface count %lld", qint64(rows.size()));
        field.render(cmd, model->property("settings").toMap(), rows);
        if (field.passes != spec["passes"].toInt())
          qFatal("Unexpected pass count %d", field.passes);
        [cmd commit];
        [pending addObject:cmd];
        canvas.update();
        control.polishItems();
        control.beginFrame();
        control.sync();
        control.render();
        control.endFrame();
      }
    };
    auto drain = [&]() {
      // A fence on the shared queue waits for both the field and Qt's draw.
      auto barrier = [queue commandBuffer];
      [barrier commit];
      [barrier waitUntilCompleted];
      if (barrier.error)
        qFatal("Metal completion failed");
      for (id<MTLCommandBuffer> cmd in pending) {
        if (cmd.error)
          qFatal("Metal error: %s", cmd.error.description.UTF8String);
        gpuSeconds += cmd.GPUEndTime - cmd.GPUStartTime;
      }
      [pending removeAllObjects];
    };
    auto read = [&](int x, int y) {
      unsigned char rgba[4] = {};
      [out getBytes:rgba
          bytesPerRow:4
           fromRegion:MTLRegionMake2D(x, y, 1, 1)
          mipmapLevel:0];
      return QVariantList{rgba[0], rgba[1], rgba[2], rgba[3]};
    };
    for (int i = 0; i < spec["warm"].toInt(); ++i)
      draw();
    drain();
    read(2, 2);
    QCoreApplication::processEvents();
    gpuSeconds = 0;
    QVariantMap info{{"width", size.width() * 2},
                     {"height", size.height() * 2},
                     {"passes", field.passes},
                     {"surfaces", spec["count"]}};
    QVariantMap result{{"gpu", QString::fromNSString(device.name)},
                       {"info", info}};
    QVariantList samples;
    int batch = spec["batch"].toInt(), rate = spec["rate"].toInt();
    qInfo("START_SAMPLE");
    QElapsedTimer timer;
    timer.start();
    for (int n = 0; n < spec["samples"].toInt(); ++n) {
      auto start = timer.nsecsElapsed();
      for (int i = 0; i < batch; ++i) {
        if (rate) {
          auto remaining =
              (n * batch + i) * 1000000000LL / rate - timer.nsecsElapsed();
          if (remaining > 0)
            QThread::usleep(remaining / 1000);
        }
        draw();
      }
      drain();
      read(2, 2);
      samples.append((timer.nsecsElapsed() - start) / 1e6);
    }
    qInfo("END_SAMPLE");
    QThread::msleep(100);
    result["fieldGpuMs"] = gpuSeconds * 1000 / (batch * samples.size());
    result["samples"] = samples;
    QVariantList pixels;
    for (int i = 1; i <= 9; i++)
      pixels.append(
          QVariant(read(i * size.width() / 5, i * size.height() / 5)));
    result["pixels"] = pixels;
    if (qEnvironmentVariableIsSet("PLASMA_FRAME")) {
      QImage img(size * 2, QImage::Format_RGBA8888);
      [out getBytes:img.bits()
          bytesPerRow:img.bytesPerLine()
           fromRegion:MTLRegionMake2D(0, 0, out.width, out.height)
          mipmapLevel:0];
      if (!img.save(qEnvironmentVariable("PLASMA_FRAME")))
        return 10;
    }
    qInfo().noquote() << "BENCH_DATA"
                      << QJsonDocument::fromVariant(result).toJson(
                             QJsonDocument::Compact);
    control.invalidate();
  }
}
