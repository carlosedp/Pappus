// The printed manual: Manual.md as a PDF. The builder is VFM-Website's
// (tools/docs/pdf.mjs, the one achene's manuals use): `make manual`.
import fs from "node:fs";
import { windDrawing } from "./tools/cover.mjs";

// glassgarden's logo, on the back cover: its brand kit's file, unchanged
const logo = fs.readFileSync(new URL("images/glassgarden-lockup-day.svg", import.meta.url), "utf8");

const colours = { plum: "#23405a", night: "#0c141c", ink: "#16202a", muted: "#5f6b76", rule: "#d5dbdf" };

export default {
  name: "pappus",
  what: `for norns · Michael Manning & Carlos de Paula${logo}`,
  site: "github.com/glassgarden/pappus",
  back: "images/screens/norns-pappus.png",
  cover: () => windDrawing({ ink: colours.plum }),
  caption: "pappus: seeds on the wind",
  colours,
  css: "print.css",
  books: { "Manual.md": { out: "pappus-manual.pdf", kind: "Player's manual" } },
};
