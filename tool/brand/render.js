// Rasterises SVG files with Chromium (exact pixel sizes, true vector rendering).
// usage: node tool/brand/render.js jobs.json
// jobs: [{ "svg": "path.svg", "out": "path.png", "w": 1024, "h": 1024, "transparent": true }]
// HTML jobs: { "html": "page.html", "out": "...", "w":, "h":, "scale": 2 }
const { chromium } = require('playwright');
const fs = require('fs');
const os = require('os');
const path = require('path');

(async () => {
  const jobs = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
  const browser = await chromium.launch();
  for (const j of jobs) {
    const page = await browser.newPage({
      viewport: { width: j.w, height: j.h },
      deviceScaleFactor: j.scale || 1,
    });
    if (j.html) {
      await page.goto('file://' + path.resolve(j.html));
      await page.evaluate(() => document.fonts.ready);
    } else {
      // A file:// page may load file:// images; about:blank may not.
      const src = 'file://' + path.resolve(j.svg);
      const tmp = path.join(os.tmpdir(), `brand-render-${process.pid}.html`);
      fs.writeFileSync(
        tmp,
        `<html><body style="margin:0;background:transparent">` +
          `<img src="${src}" style="display:block;width:${j.w}px;height:${j.h}px"></body></html>`,
      );
      await page.goto('file://' + tmp);
      const ok = await page.evaluate(async () => {
        const img = document.images[0];
        await img.decode().catch(() => {});
        return img.naturalWidth > 0;
      });
      if (!ok) throw new Error(`could not load ${j.svg}`);
    }
    fs.mkdirSync(path.dirname(j.out), { recursive: true });
    await page.screenshot({ path: j.out, omitBackground: !!j.transparent });
    await page.close();
  }
  await browser.close();
})();
