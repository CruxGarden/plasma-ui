#include <QDir>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSGRendererInterface>
#include <QSurfaceFormat>
int main(int argc, char **argv) {
  QSurfaceFormat f;
  f.setRenderableType(QSurfaceFormat::OpenGL);
  f.setVersion(3, 3);
  f.setProfile(QSurfaceFormat::CoreProfile);
  f.setSwapInterval(1);
  QSurfaceFormat::setDefaultFormat(f);
  QGuiApplication app(argc, argv);
  QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
  QQuickStyle::setStyle("Basic");
  QQmlApplicationEngine engine;
  engine.addImportPath(QCoreApplication::applicationDirPath() + "/qml");
  if (app.arguments().contains("--pearl") &&
      qEnvironmentVariableIsSet("PLASMA_DEMO_ICON"))
    engine.setInitialProperties(
        {{"iconSource",
          QUrl::fromLocalFile(qEnvironmentVariable("PLASMA_DEMO_ICON"))}});
  engine.load(QUrl(app.arguments().contains("--pearl") ? "qrc:/plasma/Pearl.qml"
                   : app.arguments().contains("--gallery")
                       ? "qrc:/plasma/Gallery.qml"
                       : "qrc:/plasma/Main.qml"));
  if (engine.rootObjects().isEmpty())
    return 1;
  return app.exec();
}
