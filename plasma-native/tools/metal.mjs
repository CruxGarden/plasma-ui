// Convert the locked desktop GLSL into Vulkan-style inputs for Qt Shader Baker.
// One 16-byte slot per value keeps the CPU and std140 layouts identical.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { execFileSync } from "node:child_process";
import path from "node:path";
const [header, out, qsb] = process.argv.slice(2);
mkdirSync(out, { recursive: true });
const sources = [
  ...readFileSync(header, "utf8").matchAll(/R"PLASMA\(([\s\S]*?)\)PLASMA"/g),
].map((m) => m[1].replaceAll("[9876]", "[16]"));
if (sources.length !== 6)
  throw Error("Expected a vertex shader and five fragment shaders");
const types = new Map();
const names = ["bg", "mask", "tint", "blur", "comp"];
const shaders = sources.slice(1).map((source) => {
  const samplers = [];
  let body = source
    .replace("#version 330 core", "")
    .replace(/\buniform (\w+) ([^;]+);/g, (_, type, list) => {
      for (const entry of list.split(",")) {
        const [, name, size] = entry.trim().match(/^(\w+)(?:\[(\d+)\])?$/);
        if (type === "sampler2D") samplers.push(name);
        else {
          const def = { type, length: Number(size || 1) };
          if (
            types.has(name) &&
            JSON.stringify(types.get(name)) !== JSON.stringify(def)
          )
            throw Error(name);
          types.set(name, def);
        }
      }
      return "";
    })
    .replace(/^out vec4 o;/m, "layout(location=0) out vec4 o;");
  return { body, samplers };
});
let block = "layout(std140,binding=0) uniform Params {\n",
  macros = "",
  cpp = "#pragma once\n#include <simd/simd.h>\nstruct alignas(16) Params {\n",
  bytes = 0;
for (const [name, { type, length }] of types) {
  const suffix = length > 1 ? "[" + length + "]" : "";
  const swizzle = {
    int: ".x",
    float: ".x",
    vec2: ".xy",
    vec3: ".xyz",
    vec4: "",
  }[type];
  if (swizzle === undefined) throw Error(type);
  block +=
    (type === "int" ? "ivec4" : "vec4") + " slot_" + name + suffix + ";\n";
  cpp +=
    (type === "int" ? "simd_int4" : "simd_float4") +
    " " +
    name +
    suffix +
    ";\n";
  bytes += 16 * length;
  if (length === 1)
    macros += "#define " + name + " slot_" + name + swizzle + "\n";
  else
    for (const shader of shaders)
      shader.body = shader.body.replace(
        new RegExp("\\b" + name + "\\[([^\\]]+)\\]", "g"),
        "slot_" + name + "[$1]" + swizzle,
      );
}
if (bytes > 4096) throw Error("Metal inline buffer limit exceeded");
cpp += "};\nstatic_assert(sizeof(Params)==" + bytes + ");\n";
for (const [i, { body, samplers }] of shaders.entries()) {
  const base = path.join(out, names[i]);
  const textures = samplers
    .map(
      (s, j) => "layout(binding=" + (j + 1) + ") uniform sampler2D " + s + ";",
    )
    .join("\n");
  writeFileSync(
    base + ".frag",
    "#version 450\n" + block + "};\n" + macros + textures + "\n" + body,
  );
  execFileSync(qsb, ["--msl", "20", "-o", base + ".qsb", base + ".frag"]);
  execFileSync(qsb, ["-x", "msl,20", "-o", base + ".metal", base + ".qsb"]);
  const msl = readFileSync(base + ".metal", "utf8");
  if (!msl.includes("main0(")) throw Error("Missing MSL entry point");
  if (!msl.includes("[[buffer(0)]]")) throw Error("Missing parameter block");
  for (const name of samplers) {
    const t = msl.match(new RegExp(name + " \\[\\[texture\\((\\d+)\\)"));
    if (!t || !msl.includes(name + "Smplr [[sampler(" + t[1] + ")]]"))
      throw Error("Missing binding " + name);
    cpp += "inline constexpr int " + name + "Index = " + t[1] + ";\n";
  }
  cpp +=
    "inline constexpr char " + names[i] + 'Source[]=R"MSL(' + msl + ')MSL";\n';
}
writeFileSync(path.join(out, "metal_shaders.h"), cpp);
