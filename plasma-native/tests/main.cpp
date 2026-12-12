#include <QBuffer>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTemporaryDir>
#include <QVideoFrame>
#include <QVideoSink>
#include <QtQuickTest/quicktest.h>
class Setup : public QObject {
  Q_OBJECT
  QTemporaryDir files;
  QTcpServer server;
  QByteArray png;

public:
  Q_INVOKABLE void video(QVideoSink *sink, QColor color) {
    QImage image(32, 32, QImage::Format_RGBA8888);
    image.fill(color);
    sink->setVideoFrame(QVideoFrame(image));
  }
  Q_INVOKABLE void clear(QVideoSink *sink) {
    sink->setVideoFrame(QVideoFrame());
  }
  Q_INVOKABLE void recycle(QQuickWindow *window) {
    window->setPersistentSceneGraph(false);
    window->setPersistentGraphics(false);
    window->hide();
    window->releaseResources();
  }
public slots:
  void applicationAvailable() {
    QQuickStyle::setStyle("Basic");
    if (qEnvironmentVariableIsSet("PLASMA_TEST_GL")) {
      QSurfaceFormat format;
      format.setVersion(3, 3);
      format.setProfile(QSurfaceFormat::CoreProfile);
      QSurfaceFormat::setDefaultFormat(format);
      QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
      QImage image(64, 64, QImage::Format_RGBA8888);
      image.fill(Qt::red);
      for (int y = 32; y < 64; y++)
        for (int x = 0; x < 64; x++)
          image.setPixelColor(x, y, Qt::blue);
      image.save(files.filePath("input.png"));
      QBuffer buffer(&png);
      buffer.open(QIODevice::WriteOnly);
      image.save(&buffer, "PNG");
      if (!server.listen(QHostAddress::LocalHost, 0))
        qFatal("Cannot start loopback image fixture");
      connect(&server, &QTcpServer::newConnection, this, [this] {
        auto socket = server.nextPendingConnection();
        connect(socket, &QTcpSocket::readyRead, socket, [socket, this] {
          socket->readAll();
          socket->write("HTTP/1.1 200 OK\r\nContent-Type: "
                        "image/png\r\nConnection: close\r\nContent-Length: " +
                        QByteArray::number(png.size()) + "\r\n\r\n" + png);
          socket->disconnectFromHost();
        });
        connect(socket, &QTcpSocket::disconnected, socket,
                &QObject::deleteLater);
      });
    }
  }
  void qmlEngineAvailable(QQmlEngine *engine) {
    auto ctx = engine->rootContext();
    ctx->setContextProperty("fixtures", this);
    ctx->setContextProperty("localImage",
                            QUrl::fromLocalFile(files.filePath("input.png")));
    ctx->setContextProperty("inlineImage",
                            QString("data:image/png;base64,") + png.toBase64());
    ctx->setContextProperty(
        "remoteImage",
        QString("http://127.0.0.1:%1/input.png").arg(server.serverPort()));
  }
};
QUICK_TEST_MAIN_WITH_SETUP(plasma, Setup)
#include "main.moc"
