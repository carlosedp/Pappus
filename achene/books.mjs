// The printed manual of pappus's script for achene: MANUAL.md as a PDF, in
// the look of achene's own manuals. See docs/manual/books.mjs: `make manual`.
import { windDrawing } from "../docs/manual/tools/cover.mjs";

export default {
  name: "pappus on achene",
  what: "pappus on achene · a control surface for the norns script",
  site: "github.com/glassgarden/pappus",
  back: "images/achene.svg",
  cover: windDrawing,
  caption: "pappus: seeds on the wind",
  css: "../docs/manual/print-achene.css",
  books: { "MANUAL.md": { out: "pappus-achene-manual.pdf", kind: "Script manual" } },
};
