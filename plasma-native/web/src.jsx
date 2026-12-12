import React, { useState, useEffect, useRef } from "react";
import { createRoot } from "react-dom/client";
import { PlasmaProvider, Plasma } from "@cruxgarden/plasma-ui";
const names = [
  "Garden",
  "Vibe",
  "Build",
  "Gyro",
  "Media",
  "Home",
  "Network",
  "Settings",
];
function App() {
  const [material, setMaterial] = useState("plasma"),
    [mood, setMood] = useState("tidal"),
    [frost, setFrost] = useState(0),
    [opacity, setOpacity] = useState(0),
    [quality, setQuality] = useState(1.25),
    [count, setCount] = useState(4),
    [scripted, setScripted] = useState(false),
    [time, setTime] = useState(0),
    [size, setSize] = useState([innerWidth, innerHeight]),
    [measuring, setMeasuring] = useState(false);
  const bench = useRef(null),
    t = useRef(0);
  function begin() {
    bench.current = {
      start: performance.now(),
      last: performance.now(),
      values: [],
      meta: {
        engine: "electron",
        metric: "animation_callback_interval_ms",
        count,
        material,
        width: size[0],
        height: size[1],
        quality,
        maxPixels: 2600000,
        mood,
        frost,
        tintOpacity: opacity,
        scripted,
        dpr: devicePixelRatio,
      },
    };
    setMeasuring(true);
  }
  useEffect(() => {
    let id,
      last = performance.now();
    function frame(now) {
      const dt = (now - last) / 1000;
      last = now;
      t.current += Math.min(0.05, Math.max(0, dt));
      if (scripted) setTime(t.current);
      const b = bench.current;
      if (b) {
        b.values.push(now - b.last);
        b.last = now;
        if (now - b.start >= 15000) {
          const a = b.values.sort((x, y) => x - y);
          console.log(
            "PLASMA_BENCH " +
              JSON.stringify({
                ...b.meta,
                samples: a.length,
                mean: a.reduce((x, y) => x + y, 0) / a.length,
                p50: a[Math.floor((a.length - 1) * 0.5)],
                p95: a[Math.floor((a.length - 1) * 0.95)],
                p99: a[Math.floor((a.length - 1) * 0.99)],
              }),
          );
          bench.current = null;
          setMeasuring(false);
        }
      }
      id = requestAnimationFrame(frame);
    }
    id = requestAnimationFrame(frame);
    return () => cancelAnimationFrame(id);
  }, [scripted]);
  useEffect(() => {
    const resize = () => setSize([innerWidth, innerHeight]);
    addEventListener("resize", resize);
    const key = (e) => {
      if (e.target.matches("input,select,button")) return;
      if (e.code === "Space") {
        e.preventDefault();
        setScripted((v) => !v);
      }
      if (e.key.toLowerCase() === "b") begin();
    };
    addEventListener("keydown", key);
    return () => {
      removeEventListener("resize", resize);
      removeEventListener("keydown", key);
    };
  }, [count, material, size, quality, mood, frost, opacity, scripted]);
  const width = (size[0] - 132) / 4;
  return (
    <PlasmaProvider
      mood={mood}
      material={material}
      frost={frost}
      opacity={opacity}
      quality={quality}
      maxSurfaces={Math.max(16, count + 1)}
      formIn
      formOut
    >
      <Plasma
        fuse={false}
        lean={false}
        className="bar"
        style={{
          position: "absolute",
          left: 24,
          top: 24,
          width: size[0] - 48,
          height: 144,
        }}
      >
        <div className="row">
          <strong style={{ flex: 1, letterSpacing: 2 }}>PLASMA WEB</strong>
          <select
            aria-label="Material"
            value={material}
            onChange={(e) => setMaterial(e.target.value)}
          >
            {[
              "plasma",
              "crystal",
              "metal",
              "mercury",
              "wood",
              "stone",
              "cloud",
            ].map((x) => (
              <option key={x}>{x}</option>
            ))}
          </select>
          <select
            aria-label="Mood"
            value={mood}
            onChange={(e) => setMood(e.target.value)}
          >
            {["tidal", "aurora", "ember"].map((x) => (
              <option key={x}>{x}</option>
            ))}
          </select>
          <button onClick={() => setScripted((x) => !x)}>
            {scripted ? "Stop motion" : "Motion"}
          </button>
          <button disabled={measuring} onClick={begin}>
            {measuring ? "Measuring…" : "Benchmark 15s"}
          </button>
        </div>
        <div className="row">
          {[
            ["Frost", frost, setFrost, 0, 1],
            ["Tint", opacity, setOpacity, 0, 1],
            ["Quality", quality, setQuality, 0.25, 2],
          ].map(([label, value, set, min, max]) => (
            <label key={label}>
              {label}
              <input
                type="range"
                min={min}
                max={max}
                step=".01"
                value={value}
                onChange={(e) => set(+e.target.value)}
              />
            </label>
          ))}
          <label>
            Surfaces
            <input
              type="number"
              min="2"
              max="16"
              value={count}
              onChange={(e) =>
                setCount(Math.max(2, Math.min(16, +e.target.value || 2)))
              }
            />
          </label>
        </div>
        <small>
          Drag surfaces or focus and use arrows. Space toggles motion. B
          measures callback intervals.
        </small>
      </Plasma>
      {Array.from({ length: count }, (_, i) => (
        <Plasma
          key={i}
          className="surface"
          draggable={!scripted}
          group="workspace"
          offset={
            scripted
              ? {
                  x: Math.sin(time * 0.8 + i) * 38,
                  y: Math.cos(time * 0.65 + i) * 28,
                }
              : undefined
          }
          style={{
            position: "absolute",
            width,
            height: Math.min(152, (size[1] - 252) / Math.ceil(count / 4) - 12),
            left: 48 + (i % 4) * (width + 12),
            top:
              212 +
              Math.floor(i / 4) *
                Math.min(164, (size[1] - 252) / Math.ceil(count / 4)),
          }}
        >
          {names[i % 8]}
        </Plasma>
      ))}
    </PlasmaProvider>
  );
}
import { capture, benchmark } from "./capture.jsx";
const root = createRoot(document.getElementById("root"));
if (location.search.includes("bench")) benchmark(root);
else if (location.search) capture(root);
else root.render(<App />);
