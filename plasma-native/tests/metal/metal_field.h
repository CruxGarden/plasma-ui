#pragma once
#include "metal_shaders.h"
#include "shape.h"
#import <Metal/Metal.h>
#include <QSize>
#include <QVariant>
#import <simd/simd.h>

// Test renderer for Stress.qml only. All shader bodies come from the same pin
// as the OpenGL backend. Textures retain GL row order until Qt composition.
class MetalField {
  using Texture = id<MTLTexture>;
  using Pipeline = id<MTLRenderPipelineState>;
  id<MTLDevice> device;
  id<MTLSamplerState> sampler;
  id<MTLFunction> vertex;
  Pipeline bg, mask, tint, blur, comp, upsample;
  bool initialized = false;
  Texture background, medium, heavy, a, scratch, height, color, frost, dummy;
  Params p{};
  QSize logical;
  std::vector<PlasmaGeometry::Shape> shapes;
  static constexpr auto rgba = MTLPixelFormatRGBA8Unorm;
  static constexpr auto halfRGBA = MTLPixelFormatRGBA16Float;

  id<MTLFunction> function(const char *source, NSString *name) {
    NSError *error = nil;
    auto options = [MTLCompileOptions new];
    auto library =
        [device newLibraryWithSource:[NSString stringWithUTF8String:source]
                             options:options
                               error:&error];
    auto fn = [library newFunctionWithName:name];
    if (!fn)
      qFatal("MSL compilation failed: %s", error.description.UTF8String);
    return fn;
  }
  Pipeline pipeline(const char *source, MTLPixelFormat format,
                    bool mrt = false) {
    auto d = [MTLRenderPipelineDescriptor new];
    d.vertexFunction = vertex;
    d.fragmentFunction = function(source, @"main0");
    d.colorAttachments[0].pixelFormat = format;
    if (mrt)
      d.colorAttachments[1].pixelFormat = format;
    NSError *error = nil;
    auto ps = [device newRenderPipelineStateWithDescriptor:d error:&error];
    if (!ps)
      qFatal("Metal pipeline: %s", error.description.UTF8String);
    return ps;
  }
  Texture allocate(QSize size, MTLPixelFormat format) {
    auto d =
        [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format
                                                           width:size.width()
                                                          height:size.height()
                                                       mipmapped:NO];
    d.usage = MTLTextureUsageShaderRead | MTLTextureUsageRenderTarget;
    d.storageMode = MTLStorageModePrivate;
    auto t = [device newTextureWithDescriptor:d];
    if (!t)
      qFatal("Metal texture allocation failed");
    return t;
  }
  void uniforms(const QVariantMap &s, const QVariantList &rows) {
    auto colorValue = [&](const char *key) {
      auto c = s.value(key).toList();
      if (c.size() != 3)
        qFatal("Invalid color");
      return simd_float4{c[0].toFloat(), c[1].toFloat(), c[2].toFloat(), 0};
    };
    p.uRes = {float(logical.width()), float(logical.height()), 0, 0};
    p.uView = {0, 0, p.uRes.x, p.uRes.y};
    p.uTime.x = s.value("time").toFloat();
    p.uMouse = {s.value("mouseX").toFloat(), s.value("mouseY").toFloat(), 0, 0};
    p.uGoo.x = s.value("blend").toFloat();
    p.uVisc.x = s.value("viscosity").toFloat();
    p.uThick.x = s.value("thickness").toFloat();
    p.uA = colorValue("colorA");
    p.uB = colorValue("colorB");
    p.uC = colorValue("colorC");
    p.uLightDir = colorValue("lightDir");
    p.uImgRes = {1, 1, 0, 0};
    p.uRough.x = s.value("roughness").toFloat();
    p.uEdgeScale.x = s.value("edgeScale").toFloat();
    p.uRefract.x = p.uDisp.x = p.uRim.x = p.uRimWidth.x = p.uSpec.x =
        p.uHair.x = p.uShim.x = p.uShimSp.x = p.uGlow.x = p.uWash.x =
            p.uGrain.x = 1;
    for (auto &pulse : p.uRip)
      pulse.z = -99;
    p.uMat.x = s.value("material").toInt();
    if (rows.isEmpty() || rows.size() > 16)
      qFatal("Unexpected surface count");
    p.uCount.x = int(rows.size());
    shapes.clear();
    for (const auto &row : rows) {
      auto r = row.toMap();
      auto val = [&](const char *k) { return r.value(k).toFloat(); };
      shapes.push_back({val("l"), val("t"), val("w"), val("h"), val("radius"),
                        val("form"), val("opacity"), val("frost"),
                        val("elevation"), QColor(r.value("tint").toString()),
                        !r.value("fuse").toBool()});
    }
    for (size_t i = 0; i < shapes.size(); ++i) {
      const auto &v = shapes[i];
      auto rr = PlasmaGeometry::cornerRadii(v, shapes, i);
      p.uP[i] = {v.l + v.w / 2, v.t + v.h / 2, v.w / 2, v.h / 2};
      p.uR[i] = {rr[0], rr[1], rr[2], rr[3]};
      p.uT[i] = {v.tint.redF(), v.tint.greenF(), v.tint.blueF(), v.opacity};
      p.uF[i].x = v.form;
      p.uFr[i].x = v.frost;
      p.uEl[i].x = v.elevation;
      p.uSolo[i].x = v.solo;
    }
  }

public:
  Texture result;
  int passes = 0;
  MetalField(id<MTLDevice> dev, QSize size) : device(dev), logical(size) {
    vertex = function(R"(#include <metal_stdlib>
using namespace metal;
vertex float4 triangle(uint i [[vertex_id]]) {return float4(i==1?3.0:-1.0,i==2?3.0:-1.0,0.,1.);})",
                      @"triangle");
    bg = pipeline(bgSource, rgba);
    mask = pipeline(maskSource, halfRGBA);
    tint = pipeline(tintSource, halfRGBA, true);
    blur = pipeline(blurSource, halfRGBA);
    comp = pipeline(compSource, rgba);
    auto d = [MTLSamplerDescriptor new];
    d.minFilter = d.magFilter = MTLSamplerMinMagFilterLinear;
    d.sAddressMode = d.tAddressMode = MTLSamplerAddressModeClampToEdge;
    sampler = [device newSamplerStateWithDescriptor:d];
    background = allocate(size * 2, rgba);
    result = allocate(size * 2, rgba);
    dummy = allocate(QSize(1, 1), rgba);
    a = allocate(size, halfRGBA);
    scratch = allocate(size, halfRGBA);
    height = allocate(size, halfRGBA);
    color = allocate(size, halfRGBA);
    frost = allocate(size, halfRGBA);
    medium = allocate(size, halfRGBA);
    heavy = allocate(size, halfRGBA);
    upsample = pipeline(blurSource, rgba);
  }
  void render(id<MTLCommandBuffer> buffer, const QVariantMap &settings,
              const QVariantList &rows) {
    // WebGL supplies zeroed textures. Mercury samples the blurred layers
    // for rough reflections even when no frost passes have populated them.
    if (!initialized) {
      for (Texture texture : {medium, heavy, dummy}) {
        auto desc = [MTLRenderPassDescriptor renderPassDescriptor];
        auto c = desc.colorAttachments[0];
        c.texture = texture;
        c.loadAction = MTLLoadActionClear;
        c.clearColor = MTLClearColorMake(0, 0, 0, 0);
        c.storeAction = MTLStoreActionStore;
        [[buffer renderCommandEncoderWithDescriptor:desc] endEncoding];
      }
      initialized = true;
    }
    uniforms(settings, rows);
    passes = 0;
    auto draw = [&](Pipeline state, Texture dest, Texture src = nil,
                    Texture second = nil) {
      auto desc = [MTLRenderPassDescriptor renderPassDescriptor];
      auto attach = [&](int i, Texture texture) {
        auto c = desc.colorAttachments[i];
        c.texture = texture;
        c.loadAction = MTLLoadActionDontCare;
        c.storeAction = MTLStoreActionStore;
      };
      attach(0, dest);
      if (second)
        attach(1, second);
      auto encoder = [buffer renderCommandEncoderWithDescriptor:desc];
      if (!encoder)
        qFatal("Metal encoder creation failed");
      [encoder setRenderPipelineState:state];
      [encoder setFragmentBytes:&p length:sizeof(p) atIndex:0];
      auto bind = [&](NSUInteger i, Texture t) {
        [encoder setFragmentTexture:t atIndex:i];
        [encoder setFragmentSamplerState:sampler atIndex:i];
      };
      if (src)
        bind(state == bg ? uImgIndex : uTexIndex, src);
      if (state == comp) {
        bind(uHIndex, height);
        bind(uSIndex, a);
        bind(uTintIndex, color);
        bind(uBgIndex, background);
        bind(uBgMIndex, medium);
        bind(uBgHIndex, heavy);
        bind(uFrostIndex, frost);
      }
      [encoder drawPrimitives:MTLPrimitiveTypeTriangle
                  vertexStart:0
                  vertexCount:3];
      [encoder endEncoding];
      ++passes;
    };
    auto pass = [&](Texture src, Texture dest, float dx, float dy) {
      p.uOut = {float(dest.width), float(dest.height), 0, 0};
      p.uDir = {dx, dy, 0, 0};
      draw(dest == background ? upsample : blur, dest, src);
    };
    auto pair = [&](Texture t, float step, int n) {
      for (int i = 0; i < n; ++i) {
        pass(t, scratch, step, 0);
        pass(scratch, t, 0, step);
      }
    };
    constexpr float k = 2.f / 1.25f;
    p.uScale.x = 2;
    draw(bg, background, dummy);
    float bb = settings.value("backgroundBlur").toFloat();
    if (bb > 0) {
      pass(background, medium, 0, 0);
      pair(medium, bb / 4, 3);
      pass(medium, background, 0, 0);
    }
    bool frosted = false, tinted = false, elevated = false;
    for (auto &v : shapes) {
      frosted |= v.frost > .002;
      tinted |= v.opacity > .002;
      elevated |= v.elevation > .002;
    }
    if (frosted || p.uMat.x == 1 || p.uMat.x == 2) {
      pass(background, scratch, 1.5 * k, 0);
      pass(scratch, medium, 0, 2.5 * k);
      pair(medium, 2.5 * k, 2);
      pass(medium, scratch, 5 * k, 0);
      pass(scratch, heavy, 0, 5 * k);
      pair(heavy, 5 * k, 2);
    }
    p.uScale.x = 1;
    draw(mask, a);
    draw(tint, color, nil, frost);
    pair(a, 1.4 * k, 3);
    if (tinted)
      pair(color, 1.4 * k, 3);
    if (frosted || elevated)
      pair(frost, 1.4 * k, 3);
    pass(a, scratch, 2 * k, 0);
    pass(scratch, height, 0, 2 * k);
    pair(height, 2 * k, 3);
    p.uScale.x = 2;
    draw(comp, result);
  }
};
