const { app, BrowserWindow } = require("electron");
const fs = require("node:fs"),
  path = require("node:path");
const spec = require("../tests/scenes.json");
const bench = JSON.parse(process.env.PLASMA_BENCH || "null");
const capture = process.env.PLASMA_CAPTURE;
if (capture || bench) setTimeout(() => app.exit(10), 60000).unref();
app
  .whenReady()
  .then(async () => {
    const win = new BrowserWindow({
      width: bench ? bench.width : capture ? spec.width : 1280,
      height: bench ? bench.height : capture ? spec.height : 720,
      useContentSize: true,
      show: !bench?.batch,
      enableLargerThanScreen: !!bench?.batch,
      webPreferences: {
        backgroundThrottling: !bench?.batch,
        contextIsolation: true,
        nodeIntegration: false,
        sandbox: true,
      },
    });
    const wc = win.webContents;
    wc.on("console-message", (event) => console.log(event.message));
    await win.loadFile(path.join(__dirname, "dist/index.html"), {
      query: bench ? { bench: "1" } : capture ? { capture: "1" } : {},
    });
    if (bench) {
      const data = await wc.executeJavaScript(
        "window.benchmark(" + JSON.stringify(bench) + ")",
      );
      if (bench.batch) await new Promise((resolve) => setTimeout(resolve, 100));
      console.log("BENCH_DATA " + JSON.stringify(data));
      app.quit();
      return;
    }
    if (!capture) return;
    fs.mkdirSync(capture, { recursive: true });
    for (const [i, c] of spec.cases.entries()) {
      const { png, ...dimensions } = await wc.executeJavaScript(
        "window.renderScene(" + i + ")",
      );
      console.log(c.name || c.material, dimensions);

      fs.writeFileSync(
        path.join(capture, "web-" + (c.name || c.material) + ".png"),
        Buffer.from(png, "base64"),
      );
    }
    app.quit();
  })
  .catch((e) => {
    console.error(e);
    app.exit(1);
  });
app.on("window-all-closed", () => app.quit());
