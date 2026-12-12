#pragma once
#include <QColor>
#include <algorithm>
#include <array>
#include <vector>

namespace PlasmaGeometry {
inline float nearEdge(float d) {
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
inline std::array<float, 4>
cornerRadii(const Shape &a, const std::vector<Shape> &all, size_t i) {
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
} // namespace PlasmaGeometry
