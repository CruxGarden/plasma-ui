#include "field.h"
#include "upstream_shaders.h"
#include <QBuffer>
#include <QImageReader>
#include <QNetworkAccessManager>
#include <QOpenGLContext>
#include <QOpenGLExtraFunctions>
#include <QOpenGLFramebufferObject>
#include <QOpenGLShaderProgram>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickOpenGLUtils>
#include <QSGTexture>
#include <QSGTextureProvider>
#include <QTimer>
#include <QVector2D>
#include <QVector3D>
#include <QVector4D>
#include <QVideoFrame>
#ifdef Q_OS_MACOS
extern bool plasmaReducedMotion();
#endif
#include <QColor>
#include <QDebug>
#include <QSize>
#include <algorithm>
#include <array>
#include <cmath>
#include <memory>
#include <stdexcept>
#include <vector>

NativeField::NativeField(QQuickItem *p) : QQuickFramebufferObject(p) {
  setMirrorVertically(true);
#ifdef Q_OS_MACOS
  m_reduced = plasmaReducedMotion();
  auto *poll = new QTimer(this);
  connect(poll, &QTimer::timeout, this, [this] {
    bool current = plasmaReducedMotion();
    if (current != m_reduced) {
      m_reduced = current;
      emit motionChanged();
    }
  });
  poll->start(1000);
#endif
  connect(&m_sink, &QVideoSink::videoFrameChanged, this,
          [this](const QVideoFrame &f) {
            if (!m_url.isEmpty())
              return;
            setImage(f.toImage(), f.isValid() ? "video" : "empty");
          });
}
NativeField::~NativeField() {
  if (pending) {
    disconnect(pending, nullptr, this, nullptr);
    pending->abort();
  }
}
void NativeField::report(const QString &error, const QVariantMap &info) {
  if (error != m_error) {
    m_error = error;
    emit renderErrorChanged();
  }
  if (info != m_diagnostics) {
    m_diagnostics = info;
    emit diagnosticsChanged();
  }
}
void NativeField::setImage(QImage image, QString status) {
  m_image = image.convertToFormat(QImage::Format_RGBA8888);
  ++m_revision;
  if (m_status != status) {
    m_status = status;
    emit imageStatusChanged();
  }
  update();
}
void NativeField::setImageSource(const QUrl &v) {
  if (v == m_url)
    return;
  m_url = v;
  if (pending) {
    auto *old = pending.data();
    pending = nullptr;
    old->abort();
  }
  emit imageSourceChanged();
  if (v.isEmpty()) {
    auto frame = m_sink.videoFrame();
    setImage(frame.toImage(), frame.isValid() ? "video" : "empty");
    return;
  }
  auto url = qmlContext(this) ? qmlContext(this)->resolvedUrl(v) : v;
  if (url.isLocalFile() || url.scheme() == "qrc" || url.isRelative()) {
    QImageReader reader(url.isLocalFile()       ? url.toLocalFile()
                        : url.scheme() == "qrc" ? ":" + url.path()
                                                : url.toString());
    reader.setAutoTransform(true);
    auto image = reader.read();
    setImage(image, image.isNull() ? "error" : "ready");
    return;
  }
  auto *engine = qmlEngine(this);
  if (!engine || !(url.scheme() == "data" || url.scheme() == "https" ||
                   url.scheme() == "http")) {
    setImage({}, "error");
    return;
  }
  setImage({}, "loading");
  QNetworkRequest request(url);
  request.setTransferTimeout(15000);
  auto *reply = engine->networkAccessManager()->get(request);
  pending = reply;
  connect(reply, &QNetworkReply::finished, reply, &QObject::deleteLater);
  connect(reply, &QNetworkReply::readyRead, this, [reply] {
    if (reply->bytesAvailable() > 32 * 1024 * 1024)
      reply->abort();
  });
  connect(reply, &QNetworkReply::finished, this, [this, reply] {
    if (pending != reply)
      return;
    pending = nullptr;
    QImage image;
    if (!reply->error() && reply->bytesAvailable() <= 32 * 1024 * 1024) {
      QBuffer buffer;
      buffer.setData(reply->readAll());
      buffer.open(QIODevice::ReadOnly);
      QImageReader reader(&buffer);
      reader.setAutoTransform(true);
      image = reader.read();
    }
    setImage(image, image.isNull() ? "error" : "ready");
  });
}
namespace {
float nearEdge(float d) {
  if (d <= 0)
    return 1;
  if (d >= 6)
    return 0;
  float x = d / 6;
  return 1 - x * x * (3 - 2 * x);
}
struct Shape {
  float l, t, w, h, r, form, opacity, frost, elevation;
  QColor tint;
  bool solo;
};
std::array<float, 4> cornerRadii(const Shape &a, const std::vector<Shape> &all,
                                 size_t i) {
  std::array<float, 4> result{};
  float aR = a.l + a.w, aB = a.t + a.h;
  int sx[] = {1, 1, -1, -1}, sy[] = {-1, 1, -1, 1};
  for (int c = 0; c < 4; c++) {
    float f = 0;
    for (size_t j = 0; j < all.size() && f < 1; j++) {
      if (i == j || a.solo || all[j].solo)
        continue;
      auto &b = all[j];
      float bR = b.l + b.w, bB = b.t + b.h;
      bool beyondX = (sx[c] > 0 ? bR > aR + 1 : b.l < a.l - 1) &&
                     (sy[c] < 0 ? bB > a.t + 1 : b.t < aB - 1);
      if (beyondX)
        f = std::max(f, nearEdge(sx[c] > 0 ? b.l - aR : a.l - bR) *
                            nearEdge(sy[c] < 0 ? b.t - a.t : aB - bB));
      bool beyondY = (sy[c] < 0 ? b.t < a.t - 1 : bB > aB + 1) &&
                     (sx[c] > 0 ? b.l < aR - 1 : bR > a.l + 1);
      if (beyondY)
        f = std::max(f, nearEdge(sy[c] < 0 ? a.t - bB : b.t - aB) *
                            nearEdge(sx[c] > 0 ? aR - bR : b.l - a.l));
    }
    result[c] = a.r * (1 - f);
  }
  return result;
}
struct Target {
  GLuint tex = 0, fb = 0;
  int w = 0, h = 0;
};
class FieldRenderer final : public QQuickFramebufferObject::Renderer {
  QOpenGLExtraFunctions *gl = nullptr;
  QPointer<NativeField> item;
  int passes = 0, limit = 0;
  QVariantMap reported;
  void notify(QString error = {}) {
    QVariantMap info{{"passes", passes},
                     {"budget", budget},
                     {"surfaces", int(shapes.size())},
                     {"width", allocated.width()},
                     {"height", allocated.height()},
                     {"source", bool(sourceProvider)},
                     {"revision", qulonglong(rev)}};
    if (error.isEmpty() && reported == info)
      return;
    reported = error.isEmpty() ? info : QVariantMap{};
    if (item)
      QMetaObject::invokeMethod(
          item,
          [receiver = item, error, info] {
            if (receiver)
              receiver->report(error, info);
          },
          Qt::QueuedConnection);
  }
  QVariantMap s;
  QVariantList rows;
  QSizeF logical;
  QImage image;
  quint64 rev = 0, uploaded = ~quint64(0);
  GLuint sampler = 0, imageTex = 0, vao = 0, vbo = 0, mrt = 0;
  int budget = 0;
  bool initialized = false, failed = false;
  QSize allocated;
  Target A, B, C, T, Fr, Bg, BgM, BgH;
  std::unique_ptr<QOpenGLShaderProgram> bg, mask, tint, blur, comp;
  std::vector<Shape> shapes;
  QPointer<QSGTextureProvider> sourceProvider;
  std::vector<float> P, R, F, Ti, FR, EL, Solo;
  std::array<float, 16> pulses{};
  float num(const char *k, float d = 0) const {
    return s.value(QString::fromLatin1(k), d).toFloat();
  }
  bool flag(const char *k, bool d = false) const {
    return s.value(QString::fromLatin1(k), d).toBool();
  }
  QString str(const char *k, const char *d) const {
    return s.value(QString::fromLatin1(k), QString::fromLatin1(d)).toString();
  }
  QVector3D moodColor(const char *key) {
    auto c = s.value(key).toList();
    return c.size() == 3
               ? QVector3D(c[0].toFloat(), c[1].toFloat(), c[2].toFloat())
               : QVector3D();
  }
  QVector3D rgb(const QString &v) {
    QColor c(v);
    if (!c.isValid())
      c = Qt::white;
    return {float(c.redF()), float(c.greenF()), float(c.blueF())};
  }
  static float field(const QVariantMap &m, const char *k, float d) {
    return m.value(QString::fromLatin1(k), d).toFloat();
  }
  std::unique_ptr<QOpenGLShaderProgram> program(const char *v, const char *f) {
    auto p = std::make_unique<QOpenGLShaderProgram>();
    if (!p->addShaderFromSourceCode(QOpenGLShader::Vertex, v) ||
        !p->addShaderFromSourceCode(QOpenGLShader::Fragment, f))
      throw std::runtime_error(p->log().toStdString());
    p->bindAttributeLocation("p", 0);
    if (!p->link())
      throw std::runtime_error(p->log().toStdString());
    return p;
  }
  void compile(int n) {
    auto sh = Upstream::shaders();
    auto build = [&](const char *f) {
      QByteArray src(f);
      src.replace("[9876]", QByteArray::number(n).prepend("[").append("]"));
      return program(sh.vert, src.constData());
    };
    bg = build(sh.bg);
    mask = build(sh.mask);
    tint = build(sh.tint);
    blur = build(sh.blur);
    comp = build(sh.comp);
    budget = n;
    P.resize(n * 4);
    R.resize(n * 4);
    Ti.resize(n * 4);
    F.resize(n);
    FR.resize(n);
    EL.resize(n);
    Solo.resize(n);
  }
  void create(Target &t) {
    gl->glGenTextures(1, &t.tex);
    gl->glBindTexture(GL_TEXTURE_2D, t.tex);
    gl->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    gl->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    gl->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    gl->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    gl->glGenFramebuffers(1, &t.fb);
  }
  void init() {
    gl = QOpenGLContext::currentContext()->extraFunctions();
    gl->initializeOpenGLFunctions();
    gl->glGenVertexArrays(1, &vao);
    gl->glBindVertexArray(vao);
    gl->glGenBuffers(1, &vbo);
    gl->glBindBuffer(GL_ARRAY_BUFFER, vbo);
    const float v[] = {-1, -1, 3, -1, -1, 3};
    gl->glBufferData(GL_ARRAY_BUFFER, sizeof(v), v, GL_STATIC_DRAW);
    gl->glEnableVertexAttribArray(0);
    gl->glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 0, nullptr);
    for (auto *t : {&A, &B, &C, &T, &Fr, &Bg, &BgM, &BgH})
      create(*t);
    gl->glGenFramebuffers(1, &mrt);
    gl->glGenSamplers(1, &sampler);
    gl->glSamplerParameteri(sampler, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    gl->glSamplerParameteri(sampler, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    gl->glSamplerParameteri(sampler, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    gl->glSamplerParameteri(sampler, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    gl->glGenTextures(1, &imageTex);
    gl->glBindTexture(GL_TEXTURE_2D, imageTex);
    gl->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    gl->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    gl->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    gl->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    GLint components = 0;
    gl->glGetIntegerv(GL_MAX_FRAGMENT_UNIFORM_COMPONENTS, &components);
    // Three vec4 arrays and four scalar arrays, conservatively padded to vec4.
    limit = std::min(256, std::max(1, (components - 128) / 28));
    initialized = true;
    qInfo() << "Plasma native GL renderer:"
            << reinterpret_cast<const char *>(gl->glGetString(GL_RENDERER));
  }
  void alloc(Target &t, int w, int h, bool color = false) {
    t.w = w;
    t.h = h;
    gl->glBindTexture(GL_TEXTURE_2D, t.tex);
    gl->glTexImage2D(GL_TEXTURE_2D, 0, color ? GL_RGBA8 : GL_RGBA16F, w, h, 0,
                     GL_RGBA, color ? GL_UNSIGNED_BYTE : GL_HALF_FLOAT,
                     nullptr);
    gl->glBindFramebuffer(GL_FRAMEBUFFER, t.fb);
    gl->glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0,
                               GL_TEXTURE_2D, t.tex, 0);
    if (gl->glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE)
      throw std::runtime_error("Incomplete render target");
  }
  void resizeTargets(QSize sz) {
    if (allocated == sz)
      return;
    int w = std::max(1, int(std::round(sz.width() * .5))),
        h = std::max(1, int(std::round(sz.height() * .5)));
    for (auto *t : {&A, &B, &C, &T, &Fr, &BgM, &BgH})
      alloc(*t, w, h);
    alloc(Bg, sz.width(), sz.height(), true);
    gl->glBindFramebuffer(GL_FRAMEBUFFER, mrt);
    gl->glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0,
                               GL_TEXTURE_2D, T.tex, 0);
    gl->glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT1,
                               GL_TEXTURE_2D, Fr.tex, 0);
    GLenum bufs[] = {GL_COLOR_ATTACHMENT0, GL_COLOR_ATTACHMENT1};
    gl->glDrawBuffers(2, bufs);
    if (gl->glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE)
      throw std::runtime_error("Incomplete MRT");
    allocated = sz;
  }
  void target(const Target &t) {
    gl->glBindFramebuffer(GL_FRAMEBUFFER, t.fb);
    gl->glViewport(0, 0, t.w, t.h);
  }
  void draw() {
    ++passes;
    gl->glDrawArrays(GL_TRIANGLES, 0, 3);
  }
  void tex(int i, GLuint t) {
    gl->glActiveTexture(GL_TEXTURE0 + i);
    gl->glBindTexture(GL_TEXTURE_2D, t);
  }
  void bind(QOpenGLShaderProgram &p) {
    if (!p.bind())
      throw std::runtime_error("Shader bind failed");
  }
  void pass(const Target &src, const Target &dst, float dx, float dy) {
    target(dst);
    tex(0, src.tex);
    blur->setUniformValue("uTex", 0);
    blur->setUniformValue("uDir", QVector2D(dx, dy));
    blur->setUniformValue("uOut", QVector2D(dst.w, dst.h));
    draw();
  }
  void pair(Target &a, Target &scratch, float step, int n) {
    for (int i = 0; i < n; i++) {
      pass(a, scratch, step, 0);
      pass(scratch, a, 0, step);
    }
  }
  void upload() {
    if (uploaded == rev)
      return;
    tex(7, imageTex);
    QImage i = image.isNull() ? QImage(1, 1, QImage::Format_RGBA8888) : image;
#if QT_VERSION >= QT_VERSION_CHECK(6, 9, 0)
    i.flip(Qt::Vertical);
#else
    i = i.mirrored(false, true);
#endif
    if (image.isNull())
      i.fill(Qt::black);
    gl->glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
    gl->glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, i.width(), i.height(), 0,
                     GL_RGBA, GL_UNSIGNED_BYTE, i.constBits());
    gl->glPixelStorei(GL_UNPACK_ALIGNMENT, 4);
    uploaded = rev;
  }
  void shapeData() {
    shapes.clear();
    for (const QVariant &v : rows) {
      auto m = v.toMap();
      Shape a{field(m, "l", 0),
              field(m, "t", 0),
              field(m, "w", 0),
              field(m, "h", 0),
              field(m, "radius", 26),
              field(m, "form", 1),
              field(m, "opacity", 0),
              field(m, "frost", 0),
              field(m, "elevation", .35f),
              QColor(m.value("tint", "#ffffff").toString()),
              !m.value("fuse", true).toBool()};
      if (a.w > 0 && a.h > 0 && a.l < logical.width() + 80 &&
          a.t < logical.height() + 80 && a.l + a.w > -80 && a.t + a.h > -80)
        shapes.push_back(a);
    }
    if (int(shapes.size()) > budget) {
      if (!overflow) {
        qWarning() << "Plasma: visible surface budget exceeded";
        overflow = true;
      }
      shapes.resize(budget);
    } else
      overflow = false;
    std::fill(P.begin(), P.end(), 0);
    std::fill(R.begin(), R.end(), 0);
    std::fill(Ti.begin(), Ti.end(), 0);
    std::fill(F.begin(), F.end(), 0);
    std::fill(FR.begin(), FR.end(), 0);
    std::fill(EL.begin(), EL.end(), 0);
    std::fill(Solo.begin(), Solo.end(), 0);
    for (size_t i = 0; i < shapes.size(); i++) {
      auto &a = shapes[i];
      P[i * 4] = a.l + a.w / 2;
      P[i * 4 + 1] = a.t + a.h / 2;
      P[i * 4 + 2] = a.w / 2;
      P[i * 4 + 3] = a.h / 2;
      auto rr = cornerRadii(a, shapes, i);
      std::copy(rr.begin(), rr.end(), R.begin() + i * 4);
      F[i] = std::max(0.f, a.form);
      QColor c = a.tint.isValid() ? a.tint : QColor(Qt::white);
      Ti[i * 4] = c.redF();
      Ti[i * 4 + 1] = c.greenF();
      Ti[i * 4 + 2] = c.blueF();
      Ti[i * 4 + 3] = std::clamp(a.opacity, 0.f, 1.f);
      FR[i] = std::clamp(a.frost, 0.f, 1.f);
      EL[i] = std::clamp(a.elevation, 0.f, 1.f);
      Solo[i] = a.solo ? 1 : 0;
    }
  }
  QVariant failedBudget;
  bool overflow = false;
  void common(QOpenGLShaderProgram &p, float scale) {
    auto f = [&](const char *k, float v) { p.setUniformValue(k, v); };
    p.setUniformValue("uRes", QVector2D(logical.width(), logical.height()));
    p.setUniformValue("uView", QVector4D(0, num("runway"), logical.width(),
                                         logical.height() - 2 * num("runway")));
    f("uScale", scale);
    f("uTime", num("time"));
    f("uGoo", num("blend", 40));
    f("uEnergy", num("energy"));
    f("uLight", flag("light") ? 1 : 0);
    f("uMouseAmt", num("mouseAmt"));
    f("uDropR", flag("pointerDrop", true) ? 15 : 0);
    f("uPull", flag("pointerPull", true) && !flag("reducedMotion") ? 1 : 0);
    f("uAmbient", flag("ambientDrops") ? 1 : 0);
    f("uScroll", num("scroll"));
    f("uVisc", std::clamp(num("viscosity", .5), 0.f, 1.f));
    f("uFlow", std::max(0.f, num("flow")));
    p.setUniformValue("uMouse", QVector2D(num("mouseX", logical.width() / 2),
                                          num("mouseY", logical.height() / 2)));
    p.setUniformValueArray("uP", P.data(), budget, 4);
    p.setUniformValueArray("uR", R.data(), budget, 4);
    p.setUniformValueArray("uT", Ti.data(), budget, 4);
    p.setUniformValueArray("uF", F.data(), budget, 1);
    p.setUniformValueArray("uFr", FR.data(), budget, 1);
    p.setUniformValueArray("uEl", EL.data(), budget, 1);
    p.setUniformValueArray("uSolo", Solo.data(), budget, 1);
    p.setUniformValue("uCount", int(shapes.size()));
    pulses.fill(0);
    for (int i = 0; i < 4; i++)
      pulses[i * 4 + 2] = -99;
    auto r = s.value("pulses").toList();
    for (int i = 0; i < std::min(4, int(r.size())); i++) {
      auto x = r[i].toList();
      if (x.size() == 4)
        for (int j = 0; j < 4; j++)
          pulses[i * 4 + j] = x[j].toFloat();
    }
    p.setUniformValueArray("uRip", pulses.data(), 4, 4);
    p.setUniformValue("uA", moodColor("colorA"));
    p.setUniformValue("uB", moodColor("colorB"));
    p.setUniformValue("uC", moodColor("colorC"));
    f("uTension", num("tension"));
    f("uThick", num("thickness", 18));
  }

public:
  ~FieldRenderer() override {
    if (!initialized || !QOpenGLContext::currentContext())
      return;
    bg.reset();
    mask.reset();
    tint.reset();
    blur.reset();
    comp.reset();
    for (auto *t : {&A, &B, &C, &T, &Fr, &Bg, &BgM, &BgH}) {
      gl->glDeleteTextures(1, &t->tex);
      gl->glDeleteFramebuffers(1, &t->fb);
    }
    gl->glDeleteFramebuffers(1, &mrt);
    gl->glDeleteSamplers(1, &sampler);
    gl->glDeleteTextures(1, &imageTex);
    gl->glDeleteBuffers(1, &vbo);
    gl->glDeleteVertexArrays(1, &vao);
  }
  void synchronize(QQuickFramebufferObject *i) override {
    auto *f = static_cast<NativeField *>(i);
    item = f;
    s = f->settings();
    rows = f->surfaces();
    logical = QSizeF(f->width(), f->height());
    image = f->image();
    rev = f->imageRevision();
    auto *src = f->sourceItem();
    sourceProvider =
        src && src->window() == f->window() && src->isTextureProvider()
            ? src->textureProvider()
            : nullptr;
  }
  void render() override {
    if (logical.isEmpty())
      return;
    auto *output = framebufferObject();
    const QSize size = output->size();
    try {
      if (!initialized)
        init();
      if (failed && s.value("maxSurfaces") == failedBudget) {
        clear(output);
        return;
      }
      failed = false;
      passes = 0;
      int n = std::max(1, int(num("maxSurfaces", 16)));
      if (n > limit)
        throw std::runtime_error(
            "Requested maxSurfaces exceeds fragment uniform budget");
      if (n != budget)
        compile(n);
      gl->glBindVertexArray(vao);
      gl->glDisable(GL_BLEND);
      gl->glDisable(GL_DEPTH_TEST);
      gl->glDisable(GL_STENCIL_TEST);
      gl->glDisable(GL_SCISSOR_TEST);
      gl->glDisable(GL_CULL_FACE);
      gl->glDisable(GL_FRAMEBUFFER_SRGB);
      gl->glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);
      // Use upstream resolution budget. Composite to full-size Qt FBO, with
      // intermediate output then blit; keeps text native resolution and gives
      // same shader pixel workload as WebGL.
      float dpr = std::min(float(size.width() / logical.width()),
                           std::max(.1f, num("quality", 1.25)));
      float pixels = logical.width() * logical.height() * dpr * dpr;
      float cap = num("maxPixels", 2600000);
      if (cap > 0 && pixels > cap)
        dpr *= std::sqrt(cap / pixels);
      QSize effect(std::max(1, int(std::round(logical.width() * dpr))),
                   std::max(1, int(std::round(logical.height() * dpr))));
      resizeTargets(effect);
      shapeData();
      upload();
      target(Bg);
      bind(*bg);
      common(*bg, dpr);
      GLuint srcTex = imageTex;
      QSize srcSize = image.size();
      bool hasImage = !image.isNull();
      if (sourceProvider) {
        auto *t = sourceProvider->texture();
        if (t && !t->isAtlasTexture()) {
          if (auto *native =
                  t->nativeInterface<QNativeInterface::QSGOpenGLTexture>()) {
            if (auto id = native->nativeTexture()) {
              srcTex = id;
              srcSize = t->textureSize();
              hasImage = true;
            }
          }
        }
      }
      tex(7, srcTex);
      gl->glBindSampler(7, sampler);
      bg->setUniformValue("uImg", 7);
      bg->setUniformValue("uImgRes", QVector2D(std::max(1, srcSize.width()),
                                               std::max(1, srcSize.height())));
      bg->setUniformValue("uHasImg", hasImage ? 1.f : 0.f);
      bg->setUniformValue("uBgColor", rgb(str("backgroundColor", "#000000")));
      bg->setUniformValue("uBgSolid", flag("solidBackground") ? 1.f : 0.f);
      bg->setUniformValue("uClear", flag("clear") ? 1.f : 0.f);
      draw();
      gl->glBindSampler(7, 0);
      bool hasTint = false, hasFrost = false, hasElev = false;
      for (auto &a : shapes) {
        hasTint |= a.opacity > .002;
        hasFrost |= a.frost > .002;
        hasElev |= a.elevation > .002;
      }
      bind(*blur);
      float k = dpr / 1.25f, bb = std::clamp(num("backgroundBlur"), 0.f, 40.f);
      if (bb > 0) {
        float step = bb * dpr * .5f / 4;
        pass(Bg, BgM, 0, 0);
        pair(BgM, B, step, 3);
        pass(BgM, Bg, 0, 0);
      }
      int mat = int(num("material"));
      if (hasFrost || mat == 1 || mat == 2) {
        pass(Bg, B, 1.5 * k, 0);
        pass(B, BgM, 0, 2.5 * k);
        pair(BgM, B, 2.5 * k, 2);
        pass(BgM, B, 5 * k, 0);
        pass(B, BgH, 0, 5 * k);
        pair(BgH, B, 5 * k, 2);
      }
      target(A);
      bind(*mask);
      common(*mask, dpr * .5f);
      draw();
      gl->glBindFramebuffer(GL_FRAMEBUFFER, mrt);
      gl->glViewport(0, 0, T.w, T.h);
      bind(*tint);
      common(*tint, dpr * .5f);
      draw();
      bind(*blur);
      float so = 1.4f * k * num("smoothness", 1);
      pair(A, B, so, 3);
      if (hasTint)
        pair(T, B, so, 3);
      if (hasFrost || hasElev)
        pair(Fr, B, so, 3);
      pass(A, B, 2 * k, 0);
      pass(B, C, 0, 2 * k);
      pair(C, B, 2 * k, 3);
      // Composite at effect resolution, not physical display resolution. Use a
      // separate Qt-managed FBO to prevent sampling a texture currently
      // attached for drawing.
      if (!compositeTarget || compositeTarget->size() != effect) {
        QOpenGLFramebufferObjectFormat fmt;
        fmt.setInternalTextureFormat(GL_RGBA8);
        compositeTarget =
            std::make_unique<QOpenGLFramebufferObject>(effect, fmt);
        if (!compositeTarget->isValid())
          throw std::runtime_error("Invalid composite FBO");
      }
      compositeTarget->bind();
      gl->glViewport(0, 0, effect.width(), effect.height());
      bind(*comp);
      common(*comp, dpr);
      auto f = [&](const char *k, float v) { comp->setUniformValue(k, v); };
      f("uRefract", num("refraction", 1));
      f("uDisp", num("dispersion", 1));
      f("uRim", num("rim", 1));
      auto rc = str("rimColor", "iridescent");
      f("uRimMode", rc == "iridescent" ? 0 : rc == "tint" ? 2 : 1);
      comp->setUniformValue("uRimColor", rgb(rc));
      f("uRimWidth", num("rimWidth", 1));
      f("uSpec", num("highlight", 1));
      f("uHair", num("edgeLine", 1));
      f("uShim", num("shimmer", 1));
      f("uShimSp", num("shimmerSpeed", 1));
      f("uGlow", num("glow", 1));
      f("uWash", num("wash", 1));
      f("uGrain", num("grain", 1));
      f("uClear", flag("clear") ? 1 : 0);
      f("uMat", mat);
      auto l = s.value("lightDir").toList();
      comp->setUniformValue(
          "uLightDir", l.size() == 3 ? QVector3D(l[0].toFloat(), l[1].toFloat(),
                                                 l[2].toFloat())
                                     : QVector3D(-.42f, -.62f, .66f));
      f("uRough", num("roughness", .28));
      f("uAniso", num("anisotropy"));
      f("uEdge", num("edge"));
      f("uEdgeScale", num("edgeScale", .01));
      f("uEdgeSharp", num("edgeSharpness"));
      f("uThick", num("thickness", 18));
      f("uTension", num("tension"));
      const char *names[] = {"uH",   "uS",   "uTint", "uBg",
                             "uBgM", "uBgH", "uFrost"};
      GLuint textures[] = {C.tex,   A.tex,   T.tex, Bg.tex,
                           BgM.tex, BgH.tex, Fr.tex};
      for (int j = 0; j < 7; j++) {
        tex(j, textures[j]);
        comp->setUniformValue(names[j], j);
      }
      draw();
      gl->glBindFramebuffer(GL_READ_FRAMEBUFFER, compositeTarget->handle());
      gl->glBindFramebuffer(GL_DRAW_FRAMEBUFFER, output->handle());
      gl->glBlitFramebuffer(0, 0, effect.width(), effect.height(), 0, 0,
                            size.width(), size.height(), GL_COLOR_BUFFER_BIT,
                            GL_LINEAR);
      gl->glBindFramebuffer(GL_FRAMEBUFFER, output->handle());
      gl->glActiveTexture(GL_TEXTURE0);
      if (auto error = gl->glGetError(); error != GL_NO_ERROR)
        throw std::runtime_error("OpenGL error " + std::to_string(error));
      notify();
      QQuickOpenGLUtils::resetOpenGLState();
    } catch (const std::exception &e) {
      qCritical() << "Plasma native render failed:" << e.what();
      failed = true;
      failedBudget = s.value("maxSurfaces");
      notify(QString::fromUtf8(e.what()));
      clear(output);
    }
  }

private:
  std::unique_ptr<QOpenGLFramebufferObject> compositeTarget;
  void clear(QOpenGLFramebufferObject *out) {
    auto *g = QOpenGLContext::currentContext()->extraFunctions();
    g->glBindFramebuffer(GL_FRAMEBUFFER, out->handle());
    g->glClearColor(0, 0, 0, 0);
    g->glClear(GL_COLOR_BUFFER_BIT);
    QQuickOpenGLUtils::resetOpenGLState();
  }
};
} // namespace
QQuickFramebufferObject::Renderer *NativeField::createRenderer() const {
  return new FieldRenderer;
}
