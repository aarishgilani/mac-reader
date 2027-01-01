// The whole film as a function of time: start(timeline) once, then render(seconds) draws that moment.
const $ = s => document.querySelector(s), $$ = s => [...document.querySelectorAll(s)];
const clamp = x => Math.min(1, Math.max(0, x)), mix = (a, b, k) => a + (b - a) * k;
const part = (t, a, length) => clamp((t - a) / length);
const ease = k => k < .5 ? 4 * k ** 3 : 1 - (2 - 2 * k) ** 3 / 2, out = k => 1 - (1 - k) ** 3;
const SENTENCE = 'It is a truth universally acknowledged, that a single man in possession of a good fortune, must be in want of a wife.'.split(' ');
const WIRE = 'M-4 138Q176 158 352 144Q528 130 708 134';   // the app's own wire, in its 704-point window

let film;   // everything that depends on when the lines are spoken

function start({lines, length}) {
  const L = Object.fromEntries(Object.entries(lines).map(([k, v]) => [k, v.start]));
  const E = Object.fromEntries(Object.entries(lines).map(([k, v]) => [k, v.end]));
  const scroll = $('#fill');
  for (const w of [330, 420, 270, 380, 300, 400]) scroll.insertAdjacentHTML('beforeend', `<div class="row"><span class="g" style="width:44px;height:44px"></span><span class="g" style="width:${w}px"></span></div>`);
  $('#w0').setAttribute('d', WIRE); $('#w1').setAttribute('d', WIRE);

  // When each thing is pressed.
  const at = {
    dmg: .42, grab: L.copy + 1.05, drop: L.copy + 2.75, done: L.done + 3.6, anyway: L.anyway + 3.55, confirm: E.anyway - .05,
    allow1: L.see + 3.0, open: L.see + 4.75, tog1: L.see + 6.05, reopen: E.see + .05,
    allow2: L.turn + .55, tog2: L.turn + 1.45, plus: L.turn2 + 1.6, choose: L.turn2 + 3.0, books: L.turn2 + 4.75,
    hear: L.first - .3, glyph: L.read + 2.55, read: E.read - .25,
  };
  const hello = L.see - .1, back = at.reopen + .85, desk = E.first + .35, turn = E.page1 + .1, end = E.page2 + .25;
  const middle = L.voice - .45;   // the welcome window moves to the middle

  const shows = [   // element, from, to
    ['#dmg', -1, .6], ['#disk', .6, L.done - .5], ['#alert', L.done - .2, at.done + .2], ['#settings', L.anyway - .75, at.confirm + .3],
    ['#sheet', at.anyway + .2, at.confirm + .15], ['#hello', hello, at.reopen + .2], ['#hello', back - .3, desk - .1],
    ['#ask', at.allow1 + .5, at.open + .15], ['#list1', at.open + .35, at.tog1 + .75], ['#list2', at.allow2 + .15, L.turn2 - .05],
    ['#list3', L.turn2 + .3, middle - .1], ['#book', desk + .25, end + .6], ['#panel', at.glyph + .1, end + .6], ['#bye', end + .65, length + 9],
  ];
  const heads = [
    ['1', 'Drag Readingale into Applications', -1, L.done - .5], ['2', 'Click Done, not Move to Trash', L.done - .25, at.done + .2],
    ['3', 'Click Open Anyway, then confirm', L.anyway - .7, at.confirm + .3], ['4', 'Follow the bird', hello, at.allow1],
    ['4', 'Turn on Screen Recording, then reopen', at.allow1 + .25, back - .4], ['4', 'Turn on Accessibility the same way', back - .1, L.turn2 - .05],
    ['4', 'On macOS 27.3 or later, add only Books', L.turn2 + .2, middle - .1], ['4', 'Wait for its natural voice', middle + .15, at.hear - .9],
    ['4', 'Hear its first sentence', at.hear - .65, desk - .1], ['', 'Open a book, then click the bird', desk + .3, at.glyph],
    ['', 'Press Read Apple Books', at.glyph + .25, at.read + .25], ['', 'It reads the page to you', at.read + .5, turn - .2], ['', 'It turns the page by itself', turn + .05, end],
  ];
  const notes = [
    ['Needs macOS 14 or later.', .7, L.done - .5], ['macOS does this because the app isn’t notarized by Apple.', L.done, at.done + .2],
    ['You do this once per download.', L.anyway, at.confirm + .3],
    ['About 350 MB, once. Needs Apple silicon; Intel Macs use Apple’s own voices.', middle + .2, desk - .1],
    ['Use page view, not scrolling view.', desk + .4, end],
  ];
  const put = (list, make) => list.map(item => { document.body.insertBefore(make(item), $('#last')); return [document.body.children[[...document.body.children].indexOf($('#last')) - 1], ...item.slice(-2)]; });
  const box = (kind, html) => { const d = document.createElement('div'); d.className = kind; d.innerHTML = html; return d; };
  const headEls = put(heads, h => box('h', (h[0] ? `<b>${h[0]}</b>` : '') + `<span>${h[1]}</span>`)), noteEls = put(notes, n => box('n', n[0]));
  headEls.slice(9).forEach(([d]) => { d.style.top = '112px'; d.style.fontSize = '64px'; });

  // Where the bird stands: feet x, feet y, width. Perches inside the welcome window move with it.
  const perch = i => t => { const [x, y] = [[117, 149], [352, 145], [587, 138]][i]; return [helloX(t) + x * 1.42, 180 + y * 1.42, 213]; };
  const helloX = t => 460 - 360 * (ease(part(t, at.allow1 + .1, .6)) - ease(part(t, middle, .7)));
  const fixed = (...p) => () => p;
  const inPanel = () => [1190 + 64 * 1.82, 78 + 218, 190];
  const hops = [   // when it lands, how long it flies, where to, how high
    [-9, 0, fixed(2150, 250, 250), 0], [1.25, .95, fixed(1460, 332, 250), 40], [at.drop + .55, .45, fixed(1485, 332, 250), 24],
    [L.done + .35, .7, fixed(1270, 332, 220), 20], [L.anyway + .05, .6, fixed(1510, 302, 230), 24],
    [hello + .8, .85, perch(0), 60], [back + .5, 1.0, perch(1), 55], [L.voice + .45, .75, perch(2), 60],
    [L.read + .7, 1.1, fixed(1482, 58, 62), 30], [at.glyph + .6, .55, inPanel, 0], [end + .9, .9, fixed(960, 828, 380), 0],
  ];
  const pointer = [   // arrives at, where
    [0, '#dmg'], [at.dmg, '#dmg'], [at.grab, '#disk .spot svg'], [at.grab + .1, '#disk .spot svg'], [at.drop, '#folder'], [at.drop + .3, '#folder'],
    [at.done - 1.2, [1250, 1010]], [at.done - .1, '#done'], [at.done + .3, '#done'], [at.anyway - 1.0, [1240, 860]], [at.anyway - .1, '#anyway'], [at.anyway + .3, '#anyway'], [at.confirm - .1, '#confirm'], [at.confirm + .3, '#confirm'],
    [at.allow1 - 1.0, [820, 830]], [at.allow1 - .1, '#allow1'], [at.allow1 + .4, '#allow1'], [at.open - .1, '#open'], [at.open + .2, '#open'], [at.tog1 - .1, '#tog1'], [at.tog1 + .3, '#tog1'], [at.reopen - .1, '#reopen'], [at.reopen + .9, '#reopen'],
    [at.allow2 - .1, '#allow2'], [at.allow2 + .1, '#allow2'], [at.tog2 - .1, '#tog2'], [at.tog2 + .6, '#tog2'], [at.plus - .1, '#plus'], [at.plus + .2, '#plus'], [at.choose - .1, '#r2 svg'], [at.choose + .3, '#r2 svg'], [at.books - .1, '#r3 svg'], [at.books + .5, '#r3 svg'],
    [at.hear - .9, [1060, 900]], [at.hear - .1, '#hear'], [at.hear + .4, '#hear'], [at.hear + 1.6, [1400, 1010]], [at.glyph - 1.0, [1400, 420]], [at.glyph - .1, '#glyph'], [at.glyph + .4, '#glyph'], [at.read - .1, '#read'], [at.read + .3, '#read'], [at.read + 1.3, [1860, 1020]],
  ];
  const hidden = [[at.done + .3, at.anyway - 1.1], [at.confirm + .3, at.allow1 - 1.0], [at.reopen + .2, back + .1], [at.books + .4, at.hear - .9], [at.hear + 1.2, at.glyph - 1.0], [at.read + .9, 99], [at.drop + .3, at.done - 1.2]];
  film = {lines, L, E, at, hello, back, desk, turn, end, middle, shows, headEls, noteEls, hops, pointer, hidden, helloX, length};
}

const visible = (t, a, b) => out(part(t, a, .3)) * (1 - part(t, b, .22));
const place = (e, shown, css = '') => { e.style.opacity = shown; e.style.visibility = shown > .002 ? 'visible' : 'hidden'; if (css) e.style.transform = css; };

function render(t) {
  const {lines, L, E, at, hello, back, desk, turn, end, middle, shows, headEls, noteEls, hops, pointer, hidden, helloX} = film;
  const seen = new Map();
  for (const [s, a, b] of shows) seen.set(s, Math.max(seen.get(s) ?? 0, visible(t, a, b)));
  for (const [s, v] of seen) place($(s), v, s === '#panel' ? `scale(${mix(.9, 1, v)})` : `translateY(${(1 - v) * 36}px) scale(${mix(.97, 1, v)})`);
  for (const [e, a, b] of headEls) place(e, visible(t, a, b), `translateY(${(1 - out(part(t, a, .35))) * 22}px)`);
  for (const [e, a, b] of noteEls) place(e, visible(t, a, b));

  // Backgrounds slide across, slowly.
  $('#deep').style.transform = `translateX(${t < desk ? mix(1940, 0, ease(part(t, hello - .55, .75))) : mix(0, -1940, ease(part(t, desk - .05, .75)))}px)`;
  const over = ease(part(t, end, .75));
  $('#last').style.transform = `translateY(${mix(1100, 0, over)}px)`;
  place($('#wire'), over > .5 ? 1 : 0, `translateY(${mix(300, 0, over)}px)`);

  // 1 to 3: installing
  const carry = ease(part(t, at.grab + .1, at.drop - at.grab - .1));
  place($('#ghost'), t > at.grab ? 1 - part(t, at.drop, .25) : 0, `translate(${mix(520, 1160, carry)}px,${mix(470, 480, carry) - Math.sin(carry * Math.PI) * 50}px) scale(${mix(1, .55, part(t, at.drop, .25)) * .92})`);
  $('#folder').style.transform = `scale(${1 + .1 * Math.sin(Math.PI * part(t, at.drop + .05, .4))})`;
  $('#scroll').style.transform = `translateY(${-mix(0, $('#scroll').offsetHeight - $('#pane').offsetHeight, ease(part(t, L.anyway + 1.1, 1.5)))}px)`;

  // 4: the welcome window
  const window_ = $('#hello'), steps = $$('.step'), three = part(t, back, .001);
  window_.style.left = helloX(t) + 'px';
  const ready = L.voice + 2.1;
  const now = t < at.tog1 + .35 ? 0 : t < at.reopen + .5 ? 1 : t < L.turn2 ? 2 : t < middle + .2 ? 3 : t < ready + .1 ? 4 : t < at.hear + .2 ? 5 : 6;
  const changes = [at.tog1 + .35, 0, L.turn2, middle + .2, ready + .1, at.hear + .2];
  const fresh = now && changes[now - 1] ? part(t, changes[now - 1], .3) : 1;
  steps.forEach((e, i) => place(e, i === now ? fresh : i === now - 1 && fresh < 1 ? 1 : 0));
  const on = three ? (t > L.voice - .1 ? 2 : 1) : 0;
  const wire = mix(mix(.195, .525, ease(part(t, back - .2, .7))), 1, ease(part(t, L.voice - .2, .7)));
  const path = $('#w1'), size = path.getTotalLength();
  path.style.strokeDasharray = `${size * wire} ${size * 2}`;
  $$('.lab').forEach((e, i) => { e.textContent = ['See the page', 'Turn the page', 'Find its voice'][i] + (i < on ? ' ✓' : ''); e.style.fontWeight = i === on ? 700 : 400; });
  // The voice starts to arrive once the app can see, as it does in the app.
  const got = t < back ? 0 : t < middle ? mix(.05, .42, part(t, back, middle - back)) : mix(.42, 1, part(t, middle, ready - middle));
  const words = Math.floor(SENTENCE.length * got);
  $('#words span').innerHTML = `<span style="color:#231815">${SENTENCE.slice(0, words).join(' ')}</span> ${SENTENCE.slice(words).join(' ')}`;
  const stage = got < .13 ? 'Setting up the voice engine...' : got < .2 ? `Downloading voices: ${Math.floor((got - .13) / .07 * 100)}%` : `Downloading the voice model: ${Math.floor((got - .2) / .8 * 100)}%`;
  $('#words p').textContent = t < at.reopen + .5 ? '☑ Then download the natural voice, about 350 MB' : got < 1 ? stage : t < at.hear + .2 ? 'The natural voice is ready.' : '';
  for (const id of ['tog1', 'tog2']) {
    const k = ease(part(t, at[id], .25)), e = $('#' + id);
    e.style.background = `color-mix(in srgb, #b3261e ${k * 100}%, #cabfbb)`; e.firstChild.style.transform = `translateX(${38 * k}px)`;
  }
  for (const [s, when] of [['#r1', at.plus + .25], ['#r2', at.choose], ['#r3', at.books]]) $(s).style.opacity = part(t, when, .3);

  // Reading
  place($('#menubar'), t > desk && t < end + .8 ? 1 : 0, `translateY(${mix(-70, 0, out(part(t, desk + .1, .5)))}px)`);
  const landed = part(t, L.read + .6, .2);
  $('#glyph svg').style.opacity = landed;
  const open = t > at.glyph && t < end + 1;
  $('#glyph').style.background = open ? '#ffd84d' : 'none'; $('#hole').setAttribute('fill', open ? '#ffd84d' : '#fff');
  const reading = t > at.read + .1, second = t > turn + .45;
  $('#stage > span').textContent = reading ? 'Reading Pride and Prejudice' : 'Ready';
  $('#sheetp > span').textContent = !reading ? 'Open a book, then press Read.' : second ? 'Mr. Bennet made no answer.' : '“But it is,” returned she; “for Mrs. Long has just been here, and she told me all about it.”';
  $('#sheetp u').style.opacity = reading ? 1 : 0; $('#sheetp u i').style.width = second ? '50%' : '100%';
  place($('#b0'), reading ? 0 : 1); place($('#b1'), reading ? 1 : 0);
  const flip = ease(part(t, turn, .9));
  $('#leaf').style.transform = `perspective(2600px) rotateY(${-100 * flip}deg)`; $('#leaf').style.visibility = flip > .97 || $('#book').style.visibility === 'hidden' ? 'hidden' : 'inherit';

  // The bird
  let i = hops.findLastIndex(h => t >= h[0] - h[1]);
  const [lands, flight, to, lift] = hops[i], k = flight ? part(t, lands - flight, flight) : 1, e = ease(k) * .6 + k * .4;
  const a = hops[Math.max(0, i - 1)][2](t), b = to(t), width = mix(a[2], b[2], e);
  const x = mix(a[0], b[0], e), y = mix(a[1], b[1], e) - Math.sin(Math.PI * k) * lift;
  const inGlyph = t > L.read + .7 && t < at.glyph + .05;
  const left = t > turn - .05 && t < turn + .85 || (k < 1 && b[0] < a[0] - 60);
  const fly = k < 1 && flight > .5;
  const mouth = Object.entries(lines).find(([id, l]) => ['first', 'page1', 'page2'].includes(id) && t >= l.start && t < l.end);
  const beak = mouth ? mouth[1].loud[Math.min(mouth[1].loud.length - 1, Math.floor((t - mouth[1].start) * 30 + .01))] : 0;
  drawBird(x, y, width, beak, left, fly ? 48 - 30 * Math.cos(t * 2 * Math.PI * 4.5) : 0, t % 4.3);
  place($('#bird'), t < L.read + .6 ? 1 : inGlyph ? 1 - part(t, L.read + .7, .1) : 1);

  // The pointer
  const centre = target => { if (Array.isArray(target)) return target; const r = $(target).getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; };
  let j = Math.max(0, pointer.findLastIndex(p => t >= p[0])), next = pointer[Math.min(j + 1, pointer.length - 1)];
  const p = centre(pointer[j][1]), q = centre(next[1]), m = ease(next === pointer[j] ? 1 : part(t, pointer[j][0], next[0] - pointer[j][0]));
  const gone = hidden.some(([a, b]) => t > a && t < b) ? 1 : 0;
  const near = Math.min(...hidden.flat().map(h => Math.abs(h - t)));
  place($('#cursor'), gone ? 0 : Math.min(1, near / .15), `translate(${mix(p[0], q[0], m)}px,${mix(p[1], q[1], m)}px)`);
  const press = Object.entries(at).filter(([id]) => id !== 'grab').map(([, v]) => t - v).filter(d => d >= 0 && d < .45)[0];
  const r = press === undefined ? 0 : press / .45;
  $('#ring').style.opacity = press === undefined ? 0 : 1 - r; $('#ring').style.transform = `scale(${mix(.3, 1.1, out(r))})`;
  $('#arrow').style.transform = `scale(${press === undefined ? 1 : 1 - .15 * Math.sin(Math.PI * clamp(press / .25))})`;
}

function drawBird(x, y, width, beak, left, wing, blink) {
  $('#bsvg').setAttribute('width', width); $('#bsvg').setAttribute('height', width * 460 / 650);
  $('#bird').style.transform = `translate(${x - width * .446}px,${y - width * .689}px)`;
  $('#flip').setAttribute('transform', left ? 'translate(580 0) scale(-1 1)' : '');
  $('#bu').setAttribute('transform', `rotate(${34 * (1 - beak)} 764 314)`); $('#bl').setAttribute('transform', `rotate(${-26 * (1 - beak)} 764 314)`);
  $('#wing').setAttribute('transform', `rotate(${wing} 580 480)`);
  $('#eye').setAttribute('ry', blink < .14 ? 19 * Math.abs(blink / .07 - 1) + 1 : 19);
}

function poster() {
  $$('body > *:not(#poster):not(#bird):not(script)').forEach(e => { e.style.display = 'none'; });
  $('#poster').style.display = 'block';
  drawBird(1480, 612, 560, 1, false, 0, 1);
}
