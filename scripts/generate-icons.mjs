import fs from "node:fs";
import path from "node:path";
import { Resvg } from "@resvg/resvg-js";
const svg = fs.readFileSync(path.resolve("public/logo.svg"), "utf-8");
const outDir = path.resolve("public/icons");
fs.mkdirSync(outDir, { recursive: true });
for (const size of [96, 180, 192, 512]) {
  const png = new Resvg(svg, { fitTo: { mode: "width", value: size } }).render().asPng();
  fs.writeFileSync(path.join(outDir, size === 96 ? "badge-96.png" : `icon-${size}.png`), png);
}
console.log("Icones gerados!");
