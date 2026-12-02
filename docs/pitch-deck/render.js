// Step 1 of 2: renders each slide in deck.html as a panel for the content area of the official
// AI Builder Cup template, into build/panels/. Step 2 is build-deck.ps1, which places the panels
// into the template with PowerPoint and exports the .pptx and the PDF.
//
//   node docs/pitch-deck/render.js            (cream background, FlowHub's page colour)
//   node docs/pitch-deck/render.js --white    (white background, like the template)
//   powershell -ExecutionPolicy Bypass -File docs/pitch-deck/build-deck.ps1
//
// Uses the Playwright already in web/.
const fs = require('fs');
const path = require('path');
const { chromium } = require(require.resolve('playwright', { paths: [path.join(__dirname, '../../web')] }));

// [section id, output name, mode]. 'std' panels start just above the slide's headline and are
// STD_H px tall, which fills the template's content area below its section title (670 pt wide).
const STD_H = 612;
const TALL_H = 660; // the template's spare slide has no section title, so its panel can start higher
const PANELS = [
  ['s-brand', '01-brand', 'brand'],
  ['s2', '02-brief-problem', 'std'],
  ['s4', '03-brief-idea', 'std'],
  ['s3', '04-opportunities-different', 'std'],
  ['s5', '05-opportunities-solves', 'std'],
  ['s8', '06-opportunities-usp', 'std'],
  ['s-features', '07-features', 'std'],
  ['s6', '08-process-flow', 'std'],
  ['s9', '09-architecture', 'std'],
  ['s-tech', '10-technologies', 'std'],
  ['s7', '11-snapshots', 'std'],
  ['s-bench', '12-benchmarking', 'std'],
  ['s10', '13-impact', 'std'],
  ['s11', '14-scale', 'std'],
  ['s12', '15-future', 'std'],
  ['s-links', '16-links', 'full'],
  ['s14', '17-sources', 'tall'],
];

(async () => {
  const white = process.argv.includes('--white');
  const out = path.join(__dirname, 'build', white ? 'panels-white' : 'panels');
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 2 });
  await page.goto('file://' + path.join(__dirname, 'deck.html'), { waitUntil: 'networkidle' });
  await page.waitForSelector('body[data-ready="1"]');
  await page.evaluate((white) => { document.body.classList.add('panels'); if (white) document.body.classList.add('white'); }, white);
  await page.waitForTimeout(400);

  let problems = 0;
  for (const [id, name, mode] of PANELS) {
    const box = await page.evaluate(({ id, mode, STD_H, TALL_H }) => {
      const sec = document.getElementById(id);
      const r = sec.getBoundingClientRect();
      const sx = window.scrollX, sy = window.scrollY;
      if (mode !== 'std' && mode !== 'tall') return { x: r.left + sx, y: r.top + sy, width: r.width, height: r.height, over: 0 };
      const title = sec.querySelector('h1.title').getBoundingClientRect();
      const top = title.top - 6;
      const H = mode === 'tall' ? TALL_H : STD_H;
      // Lowest visible content, ignoring full-slide decoration (connector layers, the road).
      let bottom = 0;
      for (const el of sec.querySelectorAll('*')) {
        if (el.closest('svg.wires, svg.road, .kicker, .foot, .dots')) continue;
        const b = el.getBoundingClientRect();
        if (b.width && b.height) bottom = Math.max(bottom, b.bottom);
      }
      return { x: r.left + sx, y: top + sy, width: r.width, height: H, over: Math.round(bottom - (top + H)) };
    }, { id, mode, STD_H, TALL_H });
    if ((mode === 'std' || mode === 'tall') && box.over > -4) { problems++; console.log(`  ! ${id}: content runs ${box.over + 4}px past the panel`); }
    await page.screenshot({ path: path.join(out, name + '.png'), clip: { x: box.x, y: box.y, width: box.width, height: box.height }, fullPage: true, omitBackground: mode === 'brand' });
    console.log(`${name}: ${Math.round(box.width)}x${Math.round(box.height)}`);
  }
  await browser.close();
  console.log(problems ? `${problems} panel(s) need fixing` : 'all panels fit');
})();
