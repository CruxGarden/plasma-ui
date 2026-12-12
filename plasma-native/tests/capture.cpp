#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSurfaceFormat>
#include <QTest>
int main(int argc, char **argv) {
  QSurfaceFormat format;
  format.setVersion(3, 3);
  format.setProfile(QSurfaceFormat::CoreProfile);
  QSurfaceFormat::setDefaultFormat(format);
  QGuiApplication app(argc, argv);
  if (argc != 4)
    return 2;
  QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
  QQuickStyle::setStyle("Basic");
  QQmlApplicationEngine engine;
  engine.addImportPath(QString::fromLocal8Bit(argv[1]));
  QDir source(argv[2]), out(argv[3]);
  out.mkpath(".");
  QFile file(source.filePath("scenes.json"));
  if (!file.open(QIODevice::ReadOnly))
    return 3;
  auto spec = QJsonDocument::fromJson(file.readAll()).toVariant().toMap();
  if (qEnvironmentVariableIsSet("PLASMA_BENCH")) {
    spec = QJsonDocument::fromJson(qgetenv("PLASMA_BENCH")).toVariant().toMap();
    engine.setInitialProperties({{"spec", spec}});
    engine.load(QUrl::fromLocalFile(source.absoluteFilePath("Bench.qml")));
    return engine.rootObjects().isEmpty() ? 8 : app.exec();
  }
  engine.setInitialProperties({{"spec", spec}});
  engine.load(QUrl::fromLocalFile(source.absoluteFilePath("Scene.qml")));
  if (engine.rootObjects().isEmpty())
    return 4;
  auto win = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
  QTest::qWait(100);
  int i = 0;
  for (auto row : spec.value("cases").toList()) {
    auto c = row.toMap();
    auto name = c.value("name", c["material"]).toString();
    QMetaObject::invokeMethod(win, "select", Q_ARG(QVariant, i++));
    if (!QTest::qWaitFor(
            [&] {
              win->grabWindow();
              return win->property("info").toMap().value("surfaces").toInt() ==
                     4;
            },
            5000)) {
      qWarning() << win->property("info");
      return 6;
    }
    auto info = win->property("info").toMap();
    if (info["passes"].toInt() != c["passes"].toInt()) {
      qWarning() << name << "unexpected pass count" << info;
      return 10;
    }
    if (c["bars"].toBool()) {
      QTest::qWait(100);
      QMetaObject::invokeMethod(win, "refresh");
      QTest::qWait(100);
    }
    qInfo() << name << info;
    QImage img = win->grabWindow();
    if (img.isNull() || !img.save(out.filePath("qt-" + name + ".png")))
      return 7;
  }

  QQmlApplicationEngine lab;
  lab.addImportPath(QString::fromLocal8Bit(argv[1]));
  lab.load(QUrl::fromLocalFile(source.absoluteFilePath("../qml/Main.qml")));
  if (lab.rootObjects().isEmpty())
    return 11;
  auto demo = qobject_cast<QQuickWindow *>(lab.rootObjects().first());
  for (bool overlay : {false, true}) {
    demo->setProperty("showOverlay", overlay);
    for (int n = 0; n < 22; ++n) {
      QTest::qWait(17);
      demo->grabWindow();
    }
    if (!demo->grabWindow()
             .scaledToWidth(1280, Qt::SmoothTransformation)
             .save(out.filePath(overlay ? "controls.png" : "lab.png")))
      return 12;
  }
}
