import React from "react";
import { flushSync } from "react-dom";
import { PlasmaProvider, Plasma } from "@cruxgarden/plasma-ui";

// Drive the production renderer without compositor pacing. Read a pixel after
// each batch, so elapsed time includes the work required to finish the batch.
export async function stress(root, spec) {
  const { width, height, count, batch } = spec;
  if (
    innerWidth !== width ||
    innerHeight !== height ||
    devicePixelRatio !== 2 ||
    matchMedia("(prefers-reduced-motion: reduce)").matches
  )
    throw Error("Unexpected screen or motion settings");
  let id = 0;
  const queue = new Map();
  window.requestAnimationFrame = (fn) => {
    queue.set(++id, fn);
    return id;
  };
  window.cancelAnimationFrame = (id) => queue.delete(id);
  let frame = 0;
  function draw() {
    flushSync(() =>
      root.render(
        <PlasmaProvider
          theme="dark"
          formIn={false}
          pointerDrop={false}
          pointerPull={false}
          material={spec.material}
          quality={2}
          maxSurfaces={16}
          frost={spec.frost}
          opacity={spec.tintOpacity}
          backgroundBlur={spec.blur}
        >
          {Array.from({ length: count }, (_, i) => (
            <Plasma
              key={i}
              lean={0}
              style={{
                position: "absolute",
                width: Math.round(width * 0.19),
                height: Math.round(height * 0.18),
                left: Math.round(
                  width *
                    (0.04 +
                      0.24 * (i % 4) +
                      0.025 * Math.sin(0.016 * frame + i)),
                ),
                top: Math.round(height * (0.05 + 0.24 * Math.floor(i / 4))),
              }}
            />
          ))}
        </PlasmaProvider>,
      ),
    );
    const callbacks = [...queue.values()];
    queue.clear();
    if (!callbacks.length) throw Error("Renderer stopped");
    frame++;
    callbacks.forEach((fn) => fn(frame * 16));
  }
  draw();
  const gl = document.querySelector("canvas")?.getContext("webgl2");
  if (
    !gl ||
    gl.drawingBufferWidth !== 2 * width ||
    gl.drawingBufferHeight !== 2 * height
  )
    throw Error("Unexpected drawing buffer");
  const ext = gl.getExtension("WEBGL_debug_renderer_info");
  const gpu = ext && gl.getParameter(ext.UNMASKED_RENDERER_WEBGL);
  const rgba = new Uint8Array(4);
  function read(x, y) {
    gl.readPixels(x, y, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, rgba);
  }
  // Check the actual shader draw count once, outside the measured loop.
  let passes = 0;
  const orig = gl.drawArrays;
  gl.drawArrays = function (...args) {
    passes++;
    return orig.apply(this, args);
  };
  draw();
  delete gl.drawArrays;
  if (passes !== spec.passes) throw Error("Unexpected passes: " + passes);
  while (frame < spec.warm) draw();
  read(2, 2);
  const samples = [];
  console.log("START_SAMPLE");
  const epoch = performance.now();
  for (let n = 0; n < spec.samples; n++) {
    const start = performance.now();
    for (let i = 0; i < batch; i++) {
      if (spec.rate) {
        const remaining =
          epoch + ((n * batch + i) * 1000) / spec.rate - performance.now();
        if (remaining > 0)
          await new Promise((resolve) => setTimeout(resolve, remaining));
      }
      draw();
      if (spec.rate) gl.flush();
    }
    read(2, 2);
    samples.push(performance.now() - start);
  }
  console.log("END_SAMPLE");
  const pixels = [];
  for (let i = 1; i <= 9; i++) {
    read(
      Math.floor((i * width) / 5),
      2 * height - Math.floor((i * height) / 5) - 1,
    );
    pixels.push(Array.from(rgba));
  }
  if (gl.isContextLost() || gl.getError() !== gl.NO_ERROR)
    throw Error("GL failure");
  return {
    samples,
    pixels,
    gpu,
    info: {
      passes,
      width: gl.drawingBufferWidth,
      height: gl.drawingBufferHeight,
    },
  };
}
