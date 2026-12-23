// Wax seals, red and grey: a wavy disc lit by an SVG filter, shot by a browser.
// node tools/art/make_seals.js assets/ui   (needs playwright)
const { chromium } = require('playwright');

const OUT = process.argv[2];
const SEALS = { sceau: '#a3231b', sceau_froid: '#5b5a5c' };

const points = [];
for (let i = 0; i < 72; i++) {
  const a = i / 72 * 6.2832;
  const r = 134 + 7 * Math.sin(a * 3 + 1) + 6 * Math.sin(a * 7) + 4 * Math.sin(a * 11 + 2);
  points.push(`${(160 + r * Math.cos(a)).toFixed(1)},${(160 + r * Math.sin(a)).toFixed(1)}`);
}

const page = (color) => `<body style="margin:0;background:transparent">
<svg width="320" height="320" viewBox="0 0 320 320"><defs>
<filter id="e" x="0" y="0" width="1" height="1" color-interpolation-filters="sRGB">
<feGaussianBlur in="SourceAlpha" stdDeviation="5" result="b"/>
<feDiffuseLighting in="b" surfaceScale="7" diffuseConstant="1.05" lighting-color="#fff" result="d"><feDistantLight azimuth="235" elevation="52"/></feDiffuseLighting>
<feComposite in="SourceGraphic" in2="d" operator="arithmetic" k1="1.15" result="m"/>
<feSpecularLighting in="b" surfaceScale="6" specularConstant=".7" specularExponent="26" lighting-color="#ffd9c8" result="s"><feDistantLight azimuth="235" elevation="50"/></feSpecularLighting>
<feComposite in="s" in2="SourceAlpha" operator="in" result="s2"/>
<feComposite in="m" in2="s2" operator="arithmetic" k2="1" k3=".55"/>
<feComposite in2="SourceAlpha" operator="in"/>
</filter></defs>
<polygon points="${points.join(' ')}" fill="${color}" filter="url(#e)"/>
<circle cx="160" cy="160" r="98" fill="#000" opacity=".22"/>
<circle cx="160" cy="161" r="97" fill="${color}"/>
<circle cx="160" cy="160" r="98" fill="none" stroke="#fff" stroke-opacity=".13" stroke-width="2"/>
</svg>`;

(async () => {
  const browser = await chromium.launch();
  const tab = await browser.newPage({ viewport: { width: 320, height: 320 }, deviceScaleFactor: 1.2 });
  for (const [name, color] of Object.entries(SEALS)) {
    await tab.setContent(page(color));
    await tab.screenshot({ path: `${OUT}/${name}.png`, omitBackground: true });
  }
  await browser.close();
})();
