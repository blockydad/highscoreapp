const { chromium } = require('playwright');
const fs = require('fs');
// Run from design/icon: node render-icons.js (needs Playwright)
const R = require('path').resolve(__dirname, '../..');
const jobs = [];
const and = {mdpi:1, hdpi:1.5, xhdpi:2, xxhdpi:3, xxxhdpi:4};
for (const [d,m] of Object.entries(and)) {
  // Legacy icon (Android 7): the full-bleed square with rounded corners.
  jobs.push(['square.svg', 48*m, `${R}/android/app/src/main/res/mipmap-${d}/ic_launcher.png`, true, '18%']);
  jobs.push(['fg.svg', 108*m, `${R}/android/app/src/main/res/mipmap-${d}/ic_launcher_foreground.png`, true]);
  jobs.push(['bg.svg', 108*m, `${R}/android/app/src/main/res/mipmap-${d}/ic_launcher_background.png`, false]);
}
const contents = JSON.parse(fs.readFileSync(`${R}/ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json`));
for (const i of contents.images) {
  const px = Math.round(parseFloat(i.size) * parseInt(i.scale));
  jobs.push(['square.svg', px, `${R}/ios/Runner/Assets.xcassets/AppIcon.appiconset/${i.filename}`, false]);
}
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  for (const [svg, px, out, alpha, radius] of jobs) {
    const data = fs.readFileSync(svg).toString('base64');
    await p.setViewportSize({width: px, height: px});
    await p.setContent(`<html><body style="margin:0;background:${alpha?'transparent':'#000'}"><img src="data:image/svg+xml;base64,${data}" width="${px}" height="${px}" style="display:block;border-radius:${radius||0}"></body></html>`);
    await p.waitForLoadState('networkidle');
    await p.screenshot({path: out, omitBackground: alpha, clip:{x:0,y:0,width:px,height:px}});
  }
  // mask preview: adaptive icon under circle / squircle / rounded square, plus iOS
  const fg = fs.readFileSync('fg.svg').toString('base64'), bg = fs.readFileSync('bg.svg').toString('base64'), sq = fs.readFileSync('square.svg').toString('base64');
  const tile = (clip, label) => `<div style="text-align:center;color:#ccc;font:13px sans-serif"><div style="width:144px;height:144px;overflow:hidden;${clip};position:relative">
     <img src="data:image/svg+xml;base64,${bg}" style="position:absolute;left:-36px;top:-36px;width:216px;height:216px">
     <img src="data:image/svg+xml;base64,${fg}" style="position:absolute;left:-36px;top:-36px;width:216px;height:216px"></div>${label}</div>`;
  await p.setViewportSize({width: 900, height: 260});
  await p.setContent(`<html><body style="margin:0;padding:30px;display:flex;gap:36px;background:#1d1f24">
   ${tile('border-radius:50%','Android circle')}${tile('border-radius:38%','Android squircle')}${tile('border-radius:16%','Android rounded square')}
   <div style="text-align:center;color:#ccc;font:13px sans-serif"><img src="data:image/svg+xml;base64,${sq}" style="width:144px;height:144px;border-radius:22.4%"><br>iPhone</div></body></html>`);
  await p.screenshot({path: 'icon-masks-preview.png'});
  await b.close();
})();
