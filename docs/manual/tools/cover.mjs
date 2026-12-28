// The covers' drawing: a stalk that has let most of its seeds go, and the
// seeds on the wind. From a fixed random seed, so every build draws the same.
function rng(seed) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
const f = (n) => +n.toFixed(2);

/** @returns {string} an SVG, viewBox 0 0 400 640 */
export function windDrawing({ ink = "#4a2a50", seedInk = "#b5651d", seed = 11 } = {}) {
  const r = rng(seed);
  const out = [];
  // one seed: bristles over a beak, the seed at its foot; `a` is which way it
  // hangs, in degrees from straight down
  const one = (x, y, size, a, strength) => {
    const n = Math.round(13 + size * 9);
    let hairs = "";
    for (let i = 0; i < n; i++) {
      const u = i / (n - 1);
      const t = ((-172 + u * 164 + (r() - 0.5) * 7) * Math.PI) / 180;
      const len = 21 * (0.86 + r() * 0.24);
      const ex = Math.cos(t) * len, ey = Math.sin(t) * len;
      hairs += `M0 0Q${f(ex * 0.5)} ${f(ey * 0.62 - 2)} ${f(ex)} ${f(ey)}`;
      for (const k of [0.6, 0.8]) {
        const w = 2.6 * (1.2 - k);
        hairs += `M${f(ex * k)} ${f(ey * k)}l${f(-ey * 0.05 * w)} ${f(-1.6)}`;
      }
    }
    out.push(
      `<g transform="translate(${f(x)} ${f(y)}) rotate(${f(a)}) scale(${f(size)})" opacity="${f(strength)}">` +
        `<path d="${hairs}" stroke-width="${f(0.42 / Math.sqrt(size))}"/>` +
        `<path d="M0 0C1 12 -1 22 0 32" stroke-width="${f(0.8 / Math.sqrt(size))}"/>` +
        `<path d="M0 31C2.6 35 2.8 42 0 47C-2.8 42 -2.6 35 0 31Z" fill="${seedInk}" fill-opacity="0.25" stroke="${seedInk}" stroke-width="${f(0.7 / Math.sqrt(size))}"/></g>`,
    );
  };

  // the stalk, its head and the few seeds that are still on it
  const hx = 96, hy = 372;
  out.push(
    `<path d="M74 520C82 470 100 430 ${hx} ${hy + 8}" stroke="url(#stalk)" stroke-width="2.2"/>`,
    `<path d="M79 520C87 470 105 430 ${hx + 4} ${hy + 8}" stroke="url(#stalk)" stroke-width="0.6" opacity="0.7"/>`,
    `<path d="M${hx - 9} ${hy + 9}C${hx - 12} ${hy - 4} ${hx + 12} ${hy - 4} ${hx + 10} ${hy + 9}C${hx + 5} ${hy + 14} ${hx - 5} ${hy + 14} ${hx - 9} ${hy + 9}Z" fill="${ink}" fill-opacity="0.14" stroke-width="1.1"/>`,
  );
  for (let i = 0; i < 9; i++) {               // bracts, folded down
    const a = (20 + i * 17.5) * (Math.PI / 180);
    out.push(`<path d="M${hx} ${hy + 11}q${f(Math.cos(a) * 10)} ${f(6 + Math.sin(a) * 8)} ${f(Math.cos(a) * 15)} ${f(12 + Math.sin(a) * 16)}" stroke-width="0.8"/>`);
  }
  for (const a of [-118, -96, -74, -52, -24, 4]) {   // held: beak at the head
    const t = ((a - 90) * Math.PI) / 180;
    const s = 1.15;
    one(hx + Math.cos(t) * 47 * s, hy + Math.sin(t) * 47 * s, s, a, 0.95);
  }

  // on the wind: up and to the right, smaller and paler as they go
  const away = [
    [176, 296, 1.45, 24], [236, 338, 1.15, 38], [214, 214, 1.3, 14], [292, 268, 1.05, 30],
    [150, 196, 0.85, 8], [300, 178, 1.2, 34], [250, 128, 0.85, 20], [350, 226, 0.75, 42],
    [344, 122, 0.8, 28], [196, 120, 0.6, 12], [300, 78, 0.6, 32], [364, 60, 0.5, 40],
    [238, 58, 0.42, 18], [328, 30, 0.36, 30], [372, 316, 0.55, 48], [146, 92, 0.36, 10],
  ];
  for (const [x, y, s, a] of away) one(x, y, s, a + (r() - 0.5) * 8, 0.4 + Math.min(s, 1.3) * 0.45);
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 640"><defs><linearGradient id="stalk" gradientUnits="userSpaceOnUse" x1="0" y1="430" x2="0" y2="518"><stop offset="0" stop-color="${ink}"/><stop offset="1" stop-color="${ink}" stop-opacity="0"/></linearGradient></defs><g fill="none" stroke="${ink}" stroke-linecap="round" stroke-linejoin="round">${out.join("")}</g></svg>`;
}
