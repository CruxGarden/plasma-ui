import { build } from "esbuild";
import fs from "node:fs";
import path from "node:path";
await build({
  entryPoints: ["src.jsx"],
  bundle: true,
  minify: true,
  define: { "process.env.NODE_ENV": '"production"' },
  alias: { "@cruxgarden/plasma-ui": path.resolve("../../dist/index.js") },
  outfile: "dist/app.js",
});
fs.writeFileSync(
  "dist/index.html",
  fs.readFileSync("index.html", "utf8").replace("/src.jsx", "./app.js"),
);
