// Drive only the test window. Nothing is recorded from the desktop.
#include <QDir>
#include <QGuiApplication>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSurfaceFormat>
#include <QTest>
#include <cmath>

static bool record(const QDir &source, const QDir &out, const QString &ffmpeg,
                   bool portrait, bool stills, const QString &finish = {}) {
  const bool panel = !finish.isEmpty();
  QQmlApplicationEngine engine;
  engine.addImportPath(QCoreApplication::applicationDirPath() + "/qml");
  QVariantMap initial{{"manualClock", true}};
  if (panel)
    initial["pearl"] = finish == "pearl";
  if (panel && qEnvironmentVariableIsSet("PLASMA_DEMO_ICON"))
    initial["iconSource"] =
        QUrl::fromLocalFile(qEnvironmentVariable("PLASMA_DEMO_ICON"));
  engine.setInitialProperties(initial);
  engine.load(
      QUrl::fromLocalFile(source.absoluteFilePath(panel      ? "Pearl.qml"
                                                  : portrait ? "Gallery.qml"
                                                             : "Main.qml")));
  if (engine.rootObjects().isEmpty())
    return false;
  auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
  const int fps = 30;
  const int duration = panel ? 12 : portrait ? 21 : 13;
  const QSize size = panel      ? QSize(1080, 1080)
                     : portrait ? QSize(864, 1536)
                                : QSize(1600, 900);
  const QString name = panel ? finish : portrait ? "materials" : "playground";
  QProcess writer;
  if (!stills) {
    writer.setProcessChannelMode(QProcess::ForwardedErrorChannel);
    writer.start(
        ffmpeg,
        {"-hide_banner", "-loglevel",
         "error",        "-y",
         "-f",           "rawvideo",
         "-pix_fmt",     "rgba",
         "-s",           QString("%1x%2").arg(size.width()).arg(size.height()),
         "-framerate",   QString::number(fps),
         "-i",           "pipe:0",
         "-an",          "-c:v",
         "libx264",      "-preset",
         "veryfast",     "-crf",
         "17",           "-pix_fmt",
         "yuv420p",      "-movflags",
         "+faststart",   out.filePath(QString(name) + ".mp4")});
    if (!writer.waitForStarted())
      return false;
  }
  QTest::qWait(80);
  window->grabWindow();
  for (int n = 0; n < duration * fps; n++) {
    if (!portrait && !panel) {
      if (n == 28)
        QTest::mousePress(window, Qt::LeftButton, Qt::NoModifier, {490, 285});
      if (n >= 29 && n <= 62) {
        double u = (n - 28) / 34.;
        QTest::mouseMove(window,
                         {490 + int(115 * (1 - std::cos(u * M_PI))),
                          285 + int(105 * (1 - std::cos(u * M_PI)))},
                         1);
      }
      if (n == 64)
        QTest::qWait(120);
      if (n == 65)
        QTest::mouseRelease(window, Qt::LeftButton, Qt::NoModifier, {720, 495});
      if (n == 94)
        window->setProperty("count", 8);
      if (n == 105)
        window->setProperty("scripted", true);
      if (n == 135)
        window->setProperty("moodIndex", 1);
      if (n == 165)
        window->setProperty("materialIndex", 1);
      if (n >= 190 && n <= 235)
        window->setProperty("frost", .7 * (n - 190) / 45);
      if (n == 245)
        window->setProperty("materialIndex", 0);
      if (n == 250)
        window->setProperty("showOverlay", true);
      if (n == 330)
        window->setProperty("showOverlay", false);
      if (n == 335)
        window->setProperty("moodIndex", 2);
    }
    QMetaObject::invokeMethod(window, "advance", Q_ARG(QVariant, 1. / fps));
    QCoreApplication::processEvents();
    bool still = panel      ? n == 32
                 : portrait ? n % 90 == 33
                            : n == 85 || n == 304 || n == 150;
    if (stills && !still)
      continue;
    auto frame =
        window->grabWindow()
            .scaled(size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation)
            .convertToFormat(QImage::Format_RGBA8888);
    if (frame.isNull() || !window->property("rendering").toBool())
      return false;
    if (still) {
      QString filename = panel      ? finish + ".png"
                         : portrait ? QString("material-%1.png").arg(1 + n / 90)
                                    : QString("lab-%1.png").arg(n);
      if (!frame.save(out.filePath(filename)))
        return false;
    }
    if (!stills) {
      if (writer.write(reinterpret_cast<const char *>(frame.constBits()),
                       frame.sizeInBytes()) != frame.sizeInBytes())
        return false;
      while (writer.bytesToWrite() > frame.sizeInBytes() * 2)
        if (!writer.waitForBytesWritten())
          return false;
    }
  }
  if (stills)
    return true;
  writer.closeWriteChannel();
  return writer.waitForFinished(60000) &&
         writer.exitStatus() == QProcess::NormalExit && writer.exitCode() == 0;
}
int main(int argc, char **argv) {
  QSurfaceFormat format;
  format.setVersion(3, 3);
  format.setProfile(QSurfaceFormat::CoreProfile);
  QSurfaceFormat::setDefaultFormat(format);
  QGuiApplication app(argc, argv);
  QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
  QQuickStyle::setStyle("Basic");
  if (argc != 4 && (argc != 5 || QString(argv[4]) != "--pearl"))
    return 2;
  QDir out(argv[2]);
  out.mkpath(".");
  if (argc == 5) {
    for (auto finish : {"pearl", "classic"})
      if (!record(QDir(argv[1]), out, argv[3], false,
                  QString(argv[3]) == "--stills", finish))
        return 1;
    return 0;
  }
  for (bool portrait : {true, false})
    if (!record(QDir(argv[1]), out, argv[3], portrait,
                QString(argv[3]) == "--stills"))
      return 1;
  return 0;
}
