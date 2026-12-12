import React from "react";
import { flushSync } from "react-dom";
import {
  PlasmaProvider,
  Plasma,
  usePlasmaRuntime,
} from "@cruxgarden/plasma-ui";
import { stress } from "./stress.jsx";
import spec from "../tests/scenes.json";
export function capture(root) {
  let id = 0;
  const queue = new Map();
  window.requestAnimationFrame = (fn) => {
    queue.set(++id, fn);
    return id;
  };
  window.cancelAnimationFrame = (id) => queue.delete(id);
  window.renderScene = async (index) => {
    const c = spec.cases[index];
    const { tintOpacity: opacity, ...settings } = c.settings || {};
    let runtime;
    function Runtime() {
      runtime = usePlasmaRuntime();
      return null;
    }
    if (settings.solidBackground) {
      settings.background = settings.backgroundColor;
      delete settings.solidBackground;
      delete settings.backgroundColor;
    }
    if (c.bars) {
      let source = document.createElement("canvas");
      const edge = 64 * devicePixelRatio;
      source.width = source.height = edge;
      const ctx = source.getContext("2d");
      ctx.fillStyle = "red";
      ctx.fillRect(0, 0, edge, edge / 2);
      ctx.fillStyle = "blue";
      ctx.fillRect(0, edge / 2, edge, edge / 2);
      settings.background = source;
    }
    for (let n = 0; n <= (c.steps || 0); n++) {
      flushSync(() =>
        root.render(
          <PlasmaProvider
            key={index}
            theme="dark"
            quality={2}
            formIn={false}
            material={c.material}
            opacity={opacity}
            {...settings}
          >
            <Runtime />
            {spec.boxes.map(([x, y, width, height], i) => (
              <Plasma
                key={i}
                style={{
                  position: "absolute",
                  left: x + (i === 2 ? n * 5 : 0),
                  top: y,
                  width,
                  height,
                }}
                fuse={i !== 3}
                lean={0}
              />
            ))}
          </PlasmaProvider>,
        ),
      );
      const frame = [...queue.values()];
      queue.clear();
      frame.forEach((fn) => fn(16 * (n + 1)));
      if (!n && c.pulse) runtime.pulse(...c.pulse);
    }

    const canvas = document.querySelector("canvas");
    if (
      !canvas ||
      canvas.style.display === "none" ||
      document.querySelector(".plasma-fallback")
    )
      throw Error("WebGL2 unavailable");
    const gl = canvas.getContext("webgl2"),
      ext = gl.getExtension("WEBGL_debug_renderer_info");
    // Read the completed WebGL buffer in the same task, before the compositor
    // can clear it. Flatten clear ground over the same window color as Qt.
    const output = document.createElement("canvas");
    output.width = canvas.width;
    output.height = canvas.height;
    const ctx = output.getContext("2d");
    ctx.fillStyle = "#101a19";
    ctx.fillRect(0, 0, output.width, output.height);
    ctx.drawImage(canvas, 0, 0);
    return {
      png: output.toDataURL().split(",")[1],
      width: canvas.width,
      height: canvas.height,
      dpr: devicePixelRatio,
      gpu: ext && gl.getParameter(ext.UNMASKED_RENDERER_WEBGL),
    };
  };
}
export function benchmark(root) {
  window.benchmark = (spec) => (spec.batch ? stress(root, spec) : paced(spec));
  const paced = (spec) =>
    new Promise((resolve, reject) => {
      const samples = [];
      let first, previous;
      function tick(now) {
        first ??= now;
        const elapsed = now - first;
        if (spec.scripted || !elapsed)
          flushSync(() =>
            root.render(
              <PlasmaProvider
                theme="dark"
                formIn={false}
                pointerDrop={false}
                pointerPull={false}
                material={spec.material}
                quality={spec.quality}
                maxSurfaces={16}
              >
                {Array.from({ length: spec.count }, (_, i) => (
                  <Plasma
                    key={i}
                    lean={0}
                    style={{
                      position: "absolute",
                      width: innerWidth * 0.19,
                      height: innerHeight * 0.18,
                      left:
                        innerWidth * (0.04 + 0.24 * (i % 4)) +
                        (spec.scripted
                          ? Math.round(Math.sin(elapsed * 0.001 + i) * 24)
                          : 0),
                      top: innerHeight * (0.05 + 0.24 * Math.floor(i / 4)),
                    }}
                  />
                ))}
              </PlasmaProvider>,
            ),
          );
        if (elapsed >= 2000) samples.push(now - previous);
        previous = now;
        if (elapsed < 17000) {
          requestAnimationFrame(tick);
          return;
        }
        const canvas = document.querySelector("canvas");
        if (
          !canvas ||
          document.querySelector(".plasma-fallback") ||
          matchMedia("(prefers-reduced-motion: reduce)").matches
        )
          return reject(Error("Unsupported reference configuration"));
        resolve({
          samples,
          dpr: devicePixelRatio,
          width: innerWidth,
          height: innerHeight,
          effect: [canvas.width, canvas.height],
        });
      }
      requestAnimationFrame(tick);
    });
}
