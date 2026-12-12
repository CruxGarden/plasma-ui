// Run the unmodified plugin with a deterministic animation clock, without
// vsync.
#include <QElapsedTimer>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QOffscreenSurface>
#include <QOpenGLContext>
#include <QOpenGLFramebufferObject>
#include <QOpenGLFunctions>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickGraphicsDevice>
#include <QQuickItem>
#include <QQuickRenderControl>
#include <QQuickRenderTarget>
#include <QQuickWindow>
#include <QThread>

int main(int argc, char **argv) {
  QSurfaceFormat fmt;
  fmt.setVersion(3, 3);
  fmt.setProfile(QSurfaceFormat::CoreProfile);
  fmt.setDepthBufferSize(24);
  fmt.setStencilBufferSize(8);
  QSurfaceFormat::setDefaultFormat(fmt);
  QGuiApplication app(argc, argv);
  if (argc != 3)
    return 2;
  auto spec =
      QJsonDocument::fromJson(qgetenv("PLASMA_BENCH")).toVariant().toMap();
  QSize size(spec["width"].toInt(), spec["height"].toInt());
  if (size.isEmpty())
    return 3;
  QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
  QOpenGLContext ctx;
  if (!ctx.create())
    return 4;
  QOffscreenSurface surface;
  surface.setFormat(ctx.format());
  surface.create();
  if (!ctx.makeCurrent(&surface))
    return 5;
  auto gl = ctx.functions();
  QOpenGLFramebufferObject fbo(size * 2);
  QQuickRenderControl control;
  QQuickWindow win(&control);
  win.resize(size);
  win.setGraphicsDevice(QQuickGraphicsDevice::fromOpenGLContext(&ctx));
  if (!control.initialize() || !fbo.isValid())
    return 6;
  auto target = QQuickRenderTarget::fromOpenGLTexture(fbo.texture(), size * 2);
  target.setDevicePixelRatio(2);
  win.setRenderTarget(target);
  QQmlEngine engine;
  engine.addImportPath(argv[1]);
  QQmlComponent component(&engine, QUrl::fromLocalFile(argv[2]));
  std::unique_ptr<QObject> obj(
      component.createWithInitialProperties({{"spec", spec}}));
  auto item = qobject_cast<QQuickItem *>(obj.get());
  if (!item) {
    qWarning() << component.errors();
    return 7;
  }
  item->setParentItem(win.contentItem());
  int frame = 0;
  auto draw = [&]() {
    if (!QMetaObject::invokeMethod(item, "tick", Q_ARG(QVariant, frame++)))
      qFatal("No tick");
    control.polishItems();
    control.beginFrame();
    control.sync();
    control.render();
    control.endFrame();
  };
  auto read = [&](int x, int y) {
    unsigned char rgba[4] = {};
    if (!fbo.bind())
      qFatal("No target");
    gl->glReadPixels(x, y, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, rgba);
    fbo.release();
    return QVariantList{rgba[0], rgba[1], rgba[2], rgba[3]};
  };
  QVariantMap result{{"gpu", QString::fromLatin1(reinterpret_cast<const char *>(
                                 gl->glGetString(GL_RENDERER)))}};
  for (int i = 0; i < spec["warm"].toInt(); i++)
    draw();
  read(2, 2);
  QCoreApplication::processEvents();
  auto info = item->property("diagnostics").toMap();
  if (!ctx.makeCurrent(&surface) ||
      info["surfaces"].toInt() != spec["count"].toInt() ||
      info["width"].toInt() != size.width() * 2 ||
      info["height"].toInt() != size.height() * 2 ||
      info["passes"].toInt() != spec["passes"].toInt()) {
    qWarning() << info;
    return 8;
  }
  result["info"] = info;
  QVariantList samples;
  int batch = spec["batch"].toInt();
  int rate = spec["rate"].toInt();
  qInfo("START_SAMPLE");
  QElapsedTimer timer;
  timer.start();
  for (int n = 0; n < spec["samples"].toInt(); n++) {
    auto start = timer.nsecsElapsed();
    for (int i = 0; i < batch; i++) {
      if (rate) {
        auto remaining =
            (n * batch + i) * 1000000000LL / rate - timer.nsecsElapsed();
        if (remaining > 0)
          QThread::usleep(remaining / 1000);
      }
      draw();
      if (rate)
        gl->glFlush();
    }
    read(2, 2);
    samples.append((timer.nsecsElapsed() - start) / 1e6);
  }
  qInfo("END_SAMPLE");
  QThread::msleep(
      100); // Allow the external sampler to read process CPU before exit.
  result["samples"] = samples;
  QVariantList pixels;
  for (int i = 1; i <= 9; i++)
    pixels.append(QVariant(read(
        i * size.width() / 5, size.height() * 2 - i * size.height() / 5 - 1)));
  result["pixels"] = pixels;
  if (qEnvironmentVariableIsSet("PLASMA_FRAME") &&
      !fbo.toImage().save(qEnvironmentVariable("PLASMA_FRAME")))
    return 10;
  if (gl->glGetError() != GL_NO_ERROR)
    return 9;
  qInfo().noquote() << "BENCH_DATA"
                    << QJsonDocument::fromVariant(result).toJson(
                           QJsonDocument::Compact);
  control.invalidate();
}
