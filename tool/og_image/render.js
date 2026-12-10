const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const root = path.resolve(__dirname, '../..');
const targets = [
  { lang: 'en', out: path.join(root, 'site/assets/og.png') },
  { lang: 'fr', out: path.join(root, 'site/assets/og-fr.png') },
];

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1200, height: 630 }, deviceScaleFactor: 1 });
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('requestfailed', r => errors.push(`${r.url()} ${r.failure().errorText}`));
  const work = fs.mkdtempSync(path.join(os.tmpdir(), 'og-'));
  try {
    for (const { lang, out } of targets) {
      await page.goto('file://' + path.join(__dirname, 'template.html'));
      const size = await page.evaluate(l => window.setup(l), lang);
      if (errors.length) throw new Error(errors.join('\n'));
      const raw = path.join(work, `${lang}.png`);
      await page.screenshot({ path: raw, clip: { x: 0, y: 0, width: 1200, height: 630 } });
      execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', raw, '-vf', 'split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];[b][p]paletteuse=dither=sierra2_4a', '-compression_level', '9', out]);
      console.log(`${path.relative(root, out)} headline ${size}px ${fs.statSync(out).size} bytes`);
    }
  } finally {
    fs.rmSync(work, { recursive: true, force: true });
    await browser.close();
  }
})().catch(e => {
  console.error(e);
  process.exit(1);
});
