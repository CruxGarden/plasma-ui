// Keep the pinned material equations intact alongside the optional native Pearl rim.
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { createHash } from "node:crypto";
const [root, out] = process.argv.slice(2);
if (!root || !out)
  throw Error(
    "Usage: node --experimental-strip-types import-upstream.mjs /path/to/plasma-ui output",
  );
fs.mkdirSync(out, { recursive: true });
const pkg = JSON.parse(
  fs.readFileSync(path.join(root, "package.json"), "utf8"),
);
if (pkg.version !== "0.8.0")
  throw Error(
    `Expected Plasma 0.8.0, found ${pkg.version}. Review new upstream before changing pin.`,
  );
const pin = JSON.parse(
  fs.readFileSync(new URL("../upstream.lock.json", import.meta.url)),
);
for (const [name, expected] of Object.entries(pin.files)) {
  const input = fs.readFileSync(path.join(root, name));
  const sha = createHash("sha256").update(input).digest("hex");
  const blob = createHash("sha1")
    .update("blob " + input.length + "\0")
    .update(input)
    .digest("hex");
  if (sha !== expected.sha256 || blob !== expected.blob)
    throw Error("Source mismatch for " + name + " at " + pin.revision);
}
const { vert, makeShaders, MAX_PULSES } = await import(
  pathToFileURL(path.resolve(root, "src/shaders.ts")).href
);
if (MAX_PULSES !== 4) throw Error("Unexpected pulse count");
// OpenGL 3.3 core accepts the same operations as GLSL ES 3.00 here.
// Deterministic inverse smoothstep: upstream uses reversed edges, undefined by GLSL.
function portable(s, composite = false) {
  s = s
    .replace(/^#version 300 es\s*/, "#version 330 core\n")
    .replace(/precision\s+highp\s+float\s*;/g, "");
  s = s.replace(/\bsmoothstep\s*\(/g, "plasmaSmoothstep(");
  const helper =
    "float plasmaSmoothstep(float a,float b,float x){ if(a==b)return x<a?0.:1.; float t=clamp((x-a)/(b-a),0.,1.); return t*t*(3.-2.*t); }\n";
  if (s.includes("plasmaSmoothstep("))
    s = s.replace("#version 330 core\n", "#version 330 core\n" + helper);
  if (composite) {
    const material = "if (uMat < .5) {";
    const rim = "uniform vec3 uRimColor;";
    if (s.split(material).length !== 2 || !s.includes(rim))
      throw Error("Composite material interface changed");
    const pearl = fs.readFileSync(new URL("../src/pearl.glsl", import.meta.url), "utf8");
    s = s.replace(rim, rim + "\nuniform float uPearlescence;")
      .replace(material, pearl.trimEnd() + " " + material);
    const original = "o = vec4(col * (cover / max(alpha, 1e-4)), alpha);";
    if (!s.includes(original))
      throw Error("Composite alpha expression changed");
    s = s.replace(
      original,
      "o = vec4(col * (cover / max(alpha, 1e-4)) * alpha, alpha);",
    );
  }
  return s;
}
// The only MAX_SHAPES substitutions in 0.8.0 are uniform array lengths.
const marker = 9876,
  sh = makeShaders(marker);
const vals = [
  portable(vert),
  portable(sh.bgFrag),
  portable(sh.maskFrag),
  portable(sh.tintFrag),
  portable(sh.blurFrag),
  portable(sh.compFrag, true),
];
const h =
  "#pragma once\nnamespace Upstream {\nstruct Shaders { const char *vert,*bg,*mask,*tint,*blur,*comp; };\ninline Shaders shaders() { return {" +
  vals.map((v) => 'R"PLASMA(' + v + ')PLASMA"').join(",\n") +
  "}; }}\n";
fs.writeFileSync(path.join(out, "upstream_shaders.h"), h);
// Native QML can use the exact pure upstream snap and mood functions, not a reimplementation.
// Node's stripTypeScriptTypes removes syntax without rewriting algorithms.
const { stripTypeScriptTypes } = await import("node:module");
for (const f of ["snap", "moods", "spring"]) {
  let s = stripTypeScriptTypes(
    fs.readFileSync(path.join(root, "src", f + ".ts"), "utf8"),
  ).replace(/\bexport\s+/g, ""); // QV4 lacks Array.flatMap. Flatten one level, preserving candidate order.
  if (f === "snap")
    s = s.replace(
      /others\.flatMap\((.*)\)\);/g,
      "[].concat.apply([],others.map($1)));",
    );
  if (f === "spring") {
    fs.writeFileSync(
      path.join(out, "velocity.js"),
      ".pragma library\n" + s.slice(0, s.indexOf("function animateSpring")),
    );
    s =
      "var clock=0, queue=[]; function requestAnimationFrame(fn){queue.push(fn);return queue.length} function cancelAnimationFrame(i){queue[i-1]=null} function advance(ms){clock+=ms;const q=queue;queue=[];q.forEach(fn=>{if(fn)fn()})}\n" +
      s.replace(/const now = .*;/, "const now = () => clock;");
  }
  fs.writeFileSync(path.join(out, f + ".js"), ".pragma library\n" + s);
}
fs.copyFileSync(path.join(root, "LICENSE"), path.join(out, "UPSTREAM-LICENSE"));
fs.writeFileSync(
  path.join(out, "source-manifest.json"),
  JSON.stringify(
    {
      version: pkg.version,
      ...pin,
      adaptations: [
        "GLSL desktop profile",
        "defined reverse smoothstep",
        "premultiplied Qt output",
        "optional native Pearl rim for Plasma",
        "one-level flatMap expansion for QV4",
        "springValue for pointer velocity and test clock for trajectory oracle",
      ],
    },
    null,
    2,
  ),
);
console.log(
  "Imported upstream shader generator, snap and mood algorithms; manifest written.",
);
