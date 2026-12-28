// achene as a line drawing with pappus on its screen, for achene/MANUAL.md, in
// the style of achene's own manuals: its board's layout, its screen and its
// ink come from an achene checkout, the frame and the lights from the
// simulator (achene_shots.lua). `make shots` runs it.
//
//   node docs/manual/tools/figures.mjs ACHENE SHOTS_DIR OUT.svg
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const [achene, shots, outFile] = process.argv.slice(2);
const tool = (f) => import(pathToFileURL(path.resolve(achene, "tools/manual", f)).href);
const { Screen, W, H } = await tool("screen.mjs");
const { INK, PAPER, GLASS, PIXEL, NOTE } = await tool("panel.mjs");
const L = JSON.parse(fs.readFileSync(path.join(achene, "hardware/layout.json"), "utf8"));
const f = (n) => +n.toFixed(2);
const kr = L.sizes.knob_d / 2, cap = L.sizes.keycap;

const words = fs.readFileSync(path.join(shots, "grain.pbm"), "utf8").split(/\s+/).filter(Boolean);
const screen = new Screen();
for (let i = 0; i < W * H; i++) screen.px[i] = words[3 + i] === "1" ? 1 : 0;
const leds = fs.readFileSync(path.join(shots, "grain.leds"), "utf8").trim().split(/\r?\n/).map((l) => l.trim().split(/\s+/).map(Number));

const NOTES = [
  ["E1", "E1 page", "top", 14], ["E3", "E2 SOS 1 · E3 SOS 2 · E4 LEVEL", "top", 54],
  ["E7", "E5–E12: the page's eight controls", "top", 128],
  ["K2", "K1–K4: what the screen says", "bottom", 36],
];
const NAMES = {
  5: "MATERIAL", 6: "GRAIN", 7: "RESON", 8: "COLOUR", 13: "SPACE", 9: "SWARM", 10: "PERFORM",
  11: "SNAPS", 12: "SIGNAL", 14: "TEMP", 15: "MOD", 16: "SHIFT",
};

const { w, h } = L.panel, top = 16, bottom = 16, pad = 2;
const s = [`<rect width="${w}" height="${h}" rx="3.5" fill="${PAPER}" stroke="${INK}" stroke-width="0.6"/>`];
const g = L.oled.glass, a = L.oled.active;
s.push(`<rect x="${g.x}" y="${g.y}" width="${g.w}" height="${g.h}" rx="1.2" fill="${GLASS}"/>`, screen.toSvg(a.x, a.y, a.w, a.h, PIXEL));
for (const j of L.jacks) s.push(`<circle cx="${j.x}" cy="${j.y}" r="4" fill="none" stroke="${INK}" stroke-width="0.5"/>`, `<circle cx="${j.x}" cy="${j.y}" r="1.9" fill="${INK}"/>`);
const u = L.usb;
s.push(`<rect x="${f(u.x - 1.7)}" y="${f(u.y - 4.5)}" width="3.4" height="9" rx="1.6" fill="none" stroke="${INK}" stroke-width="0.5"/>`);
L.encoders.forEach((e, i) => {
  const t = (-140 + ((i * 47) % 280)) * (Math.PI / 180);
  s.push(
    `<circle cx="${e.x}" cy="${e.y}" r="${kr}" fill="${PAPER}" stroke="${INK}" stroke-width="0.6"/>`,
    `<circle cx="${e.x}" cy="${e.y}" r="${f(kr * 0.74)}" fill="none" stroke="${INK}" stroke-width="0.3" opacity="0.6"/>`,
    `<line x1="${f(e.x + Math.sin(t) * kr * 0.2)}" y1="${f(e.y - Math.cos(t) * kr * 0.2)}" x2="${f(e.x + Math.sin(t) * kr * 0.68)}" y2="${f(e.y - Math.cos(t) * kr * 0.68)}" stroke="${INK}" stroke-width="0.7" stroke-linecap="round"/>`,
  );
});
for (const k of L.keys) {
  const [r, gr, b] = leds[k.n - 1], m = Math.max(r, gr, b);
  const hex = m < 4 ? "none" : "#" + [r, gr, b].map((c) => Math.round((c * 255) / m).toString(16).padStart(2, "0")).join("");
  s.push(
    `<rect x="${f(k.x - cap / 2)}" y="${f(k.y - cap / 2)}" width="${cap}" height="${cap}" rx="2.2" fill="${PAPER}" stroke="${INK}" stroke-width="0.6"/>`,
    `<rect x="${f(k.x - cap / 2 + 2)}" y="${f(k.y - cap / 2 + 1.6)}" width="${cap - 4}" height="${cap - 4.4}" rx="1.4" fill="${hex}" fill-opacity="${f(0.25 + 0.7 * (m / 255))}" stroke="${INK}" stroke-width="0.25" stroke-opacity="0.5"/>`,
  );
  const word = (y, size, text) => s.push(`<text x="${k.x}" y="${f(y)}" text-anchor="middle" font-family="Atkinson Hyperlegible, Helvetica, Arial, sans-serif" font-size="${size}" fill="${INK}">${text}</text>`);
  word(k.y - (NAMES[k.n] ? 0.6 : -0.4), 3.2, `K${k.n}`);
  if (NAMES[k.n]) word(k.y + 2.6, 2.3, NAMES[k.n]);
}
for (const [to, text, side, x] of NOTES) {
  const c = (to[0] === "E" ? L.encoders : L.keys).find((it) => it.n === +to.slice(1));
  const ty = side === "top" ? -top + 5 : h + bottom - 3.4, ly = side === "top" ? ty + 1.6 : ty - 3.6;
  let ex, ey;
  if (to[0] === "E") {
    const d = Math.hypot(x - c.x, ly - c.y) || 1;
    [ex, ey] = [c.x + ((x - c.x) / d) * (kr + 0.8), c.y + ((ly - c.y) / d) * (kr + 0.8)];
  } else {
    const q = cap / 2 + 0.8;
    [ex, ey] = [Math.max(c.x - q, Math.min(c.x + q, x)), Math.max(c.y - q, Math.min(c.y + q, ly))];
  }
  s.push(
    `<path d="M${f(x)} ${f(ly)}L${f(x)} ${f(side === "top" ? Math.min(ey, 2) : Math.max(ey, h - 2))}L${f(ex)} ${f(ey)}" fill="none" stroke="${NOTE}" stroke-width="0.25"/>`,
    `<circle cx="${f(ex)}" cy="${f(ey)}" r="0.6" fill="${NOTE}"/>`,
    `<text x="${f(x)}" y="${f(ty)}" text-anchor="middle" font-family="Atkinson Hyperlegible, Helvetica, Arial, sans-serif" font-size="3.1" fill="${NOTE}">${text}</text>`,
  );
}
fs.writeFileSync(outFile, `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${-pad} ${-top} ${f(w + 2 * pad)} ${f(h + top + bottom)}" width="${f((w + 4) * 4)}" height="${f((h + top + bottom) * 4)}">
<title>pappus on achene</title>
${s.join("\n")}
</svg>
`);
console.log(outFile);
