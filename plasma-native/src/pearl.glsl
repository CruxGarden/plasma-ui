// Pearl is opt-in. Use the normal of the fused outline, so a join has
// one continuous reflection and no highlights along the former seam.
if (uMat < .5 && uRimMode > 2.5) {
  float phase = uTime * uShimSp * .19634954;
  float wave = dot(vp, vec2(.014, .008)) - phase;
  float drift = .026 * sin(wave) + .014 * sin(2. * phase + n.x * 3.);
  float hue = .342 - .215 * n.y + .042 * n.x + drift + .075 * depth;
  vec3 film = pow(max(pal(hue), vec3(0.)), vec3(1.35));
  vec3 lip = mix(uRimColor, film, clamp(uPearlescence * 2.95, 0., 1.));
  // A narrow spectral lip and a second, fainter return inside the glass.
  // Signed distance is measured in logical pixels independent of resolution.
  float width = max(.05, uRimWidth);
  float x = sd / width;
  float arc = exp(-abs(x - .94) * 1.36);
  float rail = exp(-abs(x - 3.25) * 2.25);
  float key = pow(.5 + .5 * cos(wave + 2. * n.x), 7.);
  vec3 gleam = mix(uRimColor, vec3(1.), .77);
  plasma += lip * (.48 * arc + .12 * rail + .14 * fres) * hl * uRim;
  plasma += gleam * (.11 + .39 * key) * arc * hl * uHair;
  plasma += gleam * (.38 * spec + .16 * key * fres) * hl * uSpec;
  plasma += uRimColor * (.009 + .007 * sin(wave)) * lift * (1. - talpha) * uShim;
} else
