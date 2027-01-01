// Draws film.html frame by frame.
// render.cjs <work folder>            every frame, piped into ffmpeg as <work>/picture.mp4
// render.cjs <work folder> 3.2 17 …   only these moments, as <work>/still-<seconds>.png
// render.cjs <work folder> poster     the poster frame, as <work>/poster.png
const {chromium} = require('playwright'), {spawn} = require('child_process'), fs = require('fs'), path = require('path');
const [work, ...picks] = process.argv.slice(2), timeline = JSON.parse(fs.readFileSync(path.join(work, 'timeline.json')));
const PAGES = 2;
(async () => {
  const browser = await chromium.launch();
  const open = async () => {
    const page = await browser.newPage({viewport: {width: 1920, height: 1080}});
    page.on('pageerror', error => { console.error(error); process.exit(1); });
    await page.goto('file://' + path.join(__dirname, 'film.html'));
    await page.evaluate(async t => { start(t); render(0); await Promise.all([400, 600].map(w => document.fonts.load(w + ' 40px Literata'))); await document.fonts.ready; }, timeline);
    return page;
  };
  const shoot = async (page, t, how) => { await page.evaluate(t => render(t), t); return page.screenshot(how); };
  if (picks[0] === 'poster') {
    const page = await open();
    await page.evaluate(() => poster());
    await page.screenshot({path: path.join(work, 'poster.png')});
  } else if (picks.length) {
    const page = await open();
    for (const t of picks) await shoot(page, +t, {path: path.join(work, `still-${(+t).toFixed(2).padStart(5, '0')}.png`)});
  } else {
    const ffmpeg = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'image2pipe', '-c:v', 'mjpeg', '-framerate', String(timeline.fps), '-i', '-',
      '-vf', 'scale=in_color_matrix=bt601:in_range=pc,format=gbrp,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p', '-c:v', 'libx264', '-preset', 'slow', '-crf', '20', '-tune', 'animation', '-threads', '2',
      '-profile:v', 'high', '-color_range', 'tv', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-g', '150', path.join(work, 'picture.mp4')], {stdio: ['pipe', 'inherit', 'inherit']});
    const pages = await Promise.all(Array.from({length: PAGES}, open)), frames = Math.round(timeline.length * timeline.fps);
    for (let i = 0; i < frames; i += PAGES) {
      const shots = await Promise.all(pages.map((page, n) => i + n < frames ? shoot(page, (i + n) / timeline.fps, {type: 'jpeg', quality: 97}) : null));
      for (const shot of shots) if (shot && !ffmpeg.stdin.write(shot)) await new Promise(done => ffmpeg.stdin.once('drain', done));
      if (i % 300 === 0) console.log(`${i} of ${frames} frames`);
    }
    ffmpeg.stdin.end();
    await new Promise(done => ffmpeg.on('close', done));
  }
  await browser.close();
})();
