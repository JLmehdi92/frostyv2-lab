const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const root = path.resolve(__dirname, '../..');
const targets = [
  { lang: 'en', width: 1200, height: 630, out: path.join(root, 'site/assets/og.png') },
  { lang: 'fr', width: 1200, height: 630, out: path.join(root, 'site/assets/og-fr.png') },
  { lang: 'en', width: 1280, height: 640, out: path.join(root, '.github/assets/social-preview.png') },
];

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1200, height: 630 }, deviceScaleFactor: 1 });
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('requestfailed', r => errors.push(`${r.url()} ${r.failure().errorText}`));
  const work = fs.mkdtempSync(path.join(os.tmpdir(), 'og-'));
  try {
    const only = process.argv.slice(2);
    for (const { lang, width, height, out } of targets.filter(t => !only.length || only.includes(path.basename(t.out, '.png')))) {
      await page.setViewportSize({ width, height });
      await page.goto('file://' + path.join(__dirname, 'template.html'));
      const size = await page.evaluate(a => window.setup(...a), [lang, width, height]);
      if (errors.length) throw new Error(errors.join('\n'));
      const raw = path.join(work, path.basename(out));
      await page.screenshot({ path: raw, clip: { x: 0, y: 0, width, height } });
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
