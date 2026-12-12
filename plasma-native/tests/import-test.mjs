import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { fileURLToPath } from "node:url";
import { spawnSync } from "node:child_process";
const temp = fs.mkdtempSync(path.join(os.tmpdir(), "plasma-import-"));
try {
  const root = fileURLToPath(new URL("../../", import.meta.url));
  const run = (dir) =>
    spawnSync(
      process.execPath,
      [
        "--experimental-strip-types",
        fileURLToPath(new URL("../tools/import-upstream.mjs", import.meta.url)),
        dir,
        temp,
      ],
      { encoding: "utf8" },
    );
  const result = run(root);
  assert.equal(result.status, 0, result.stderr);
  const read = (name) => fs.readFileSync(path.join(temp, name), "utf8");
  const h = read("upstream_shaders.h");
  for (const part of [
    "#version 330 core",
    "uP[9876]",
    "plasmaSmoothstep",
    "* alpha, alpha)",
  ])
    assert(h.includes(part));
  assert(!h.includes("precision highp"));
  assert(!read("snap.js").includes("flatMap"));
  const pin = JSON.parse(read("source-manifest.json"));
  for (const name of Object.keys(pin.files)) {
    fs.mkdirSync(path.dirname(path.join(temp, name)), { recursive: true });
    fs.copyFileSync(path.join(root, name), path.join(temp, name));
  }
  fs.appendFileSync(
    path.join(temp, "src/shaders.ts"),
    "\nthrow Error('executed')",
  );
  assert.match(run(temp).stderr, /Source mismatch for src\/shaders.ts/);
} finally {
  fs.rmSync(temp, { recursive: true, force: true });
}
