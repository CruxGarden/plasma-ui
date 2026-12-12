#pragma once
#include <QImage>
#include <QNetworkReply>
#include <QPointer>
#include <QQuickFramebufferObject>
#include <QUrl>
#include <QVariantMap>
#include <QVideoSink>
class NativeField : public QQuickFramebufferObject {
  Q_OBJECT
  QML_ELEMENT
  Q_PROPERTY(
      bool systemReducedMotion READ systemReducedMotion NOTIFY motionChanged)
  Q_PROPERTY(QString renderError READ renderError NOTIFY renderErrorChanged)
  Q_PROPERTY(QString imageStatus READ imageStatus NOTIFY imageStatusChanged)
  Q_PROPERTY(QVariantMap diagnostics READ diagnostics NOTIFY diagnosticsChanged)
  Q_PROPERTY(QVariantMap settings READ settings WRITE setSettings NOTIFY
                 settingsChanged)
  Q_PROPERTY(QVariantList surfaces READ surfaces WRITE setSurfaces NOTIFY
                 surfacesChanged)
  Q_PROPERTY(QUrl imageSource READ imageSource WRITE setImageSource NOTIFY
                 imageSourceChanged)
  Q_PROPERTY(QVideoSink *videoSink READ videoSink CONSTANT)
  Q_PROPERTY(QQuickItem *sourceItem READ sourceItem WRITE setSourceItem NOTIFY
                 sourceItemChanged)
public:
  explicit NativeField(QQuickItem *p = nullptr);
  ~NativeField() override;
  bool systemReducedMotion() const { return m_reduced; }
  QString renderError() const { return m_error; }
  QString imageStatus() const { return m_status; }
  QVariantMap diagnostics() const { return m_diagnostics; }
  void report(const QString &error, const QVariantMap &info);
  Renderer *createRenderer() const override;
  QVariantMap settings() const { return m_settings; }
  QVariantList surfaces() const { return m_surfaces; }
  QUrl imageSource() const { return m_url; }
  QVideoSink *videoSink() { return &m_sink; }
  QQuickItem *sourceItem() const { return m_sourceItem.data(); }
  void setSourceItem(QQuickItem *v) {
    if (v == this || v == m_sourceItem)
      return;
    m_sourceItem = v;
    emit sourceItemChanged();
    update();
  }
  void setSettings(const QVariantMap &v) {
    m_settings = v;
    emit settingsChanged();
    update();
  }
  void setSurfaces(const QVariantList &v) {
    m_surfaces = v;
    emit surfacesChanged();
    update();
  }
  void setImageSource(const QUrl &v);
  QImage image() const { return m_image; }
  quint64 imageRevision() const { return m_revision; }
signals:
  void motionChanged();
  void renderErrorChanged();
  void imageStatusChanged();
  void diagnosticsChanged();
  void sourceItemChanged();
  void settingsChanged();
  void surfacesChanged();
  void imageSourceChanged();

private:
  void setImage(QImage image, QString status);
  bool m_reduced = false;
  QString m_error, m_status = "empty";
  QVariantMap m_diagnostics;
  QPointer<QNetworkReply> pending;
  QVariantMap m_settings;
  QVariantList m_surfaces;
  QUrl m_url;
  QImage m_image;
  quint64 m_revision = 0;
  QVideoSink m_sink;
  QPointer<QQuickItem> m_sourceItem;
};
