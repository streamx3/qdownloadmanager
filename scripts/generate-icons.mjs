// Run on macOS with Sharp installed, or QDM_SHARP_MODULE pointing to its entry.
// Outputs are checked in; normal app builds do not need Node, Sharp, or Xcode.
import { mkdir, readFile, writeFile, copyFile, mkdtemp, rm } from "node:fs/promises";
import { execFileSync } from "node:child_process";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
const { default: sharp } = await import(process.env.QDM_SHARP_MODULE || "sharp");
const root = fileURLToPath(new URL("../", import.meta.url));
const assets = join(root, "assets/icons"), extension = join(root, "extension/icons");
await mkdir(extension, { recursive: true });
const source = await readFile(join(assets, "qdownloadmanager.svg"));
// Chrome owns the toolbar spacing. Crop the desktop artwork's transparent inset.
const chromeSource = Buffer.from(source.toString().replace('viewBox="0 0 1024 1024"', 'viewBox="64 64 896 896"'));
const sizes = [16, 32, 48, 64, 128, 256, 512, 1024];
const pngs = new Map();
for (const size of sizes) {
  const png = await sharp(source, { density: 192 }).resize(size, size).png().toBuffer();
  pngs.set(size, png);
  await writeFile(join(assets, `qdownloadmanager-${size}.png`), png);
  if ([16, 32, 48, 128].includes(size)) {
    const chromePng = await sharp(chromeSource, { density: 192 }).resize(size, size).png().toBuffer();
    await writeFile(join(extension, `icon-${size}.png`), chromePng);
  }
}
// Windows supports PNG-compressed ICO entries, including the 256px image.
const icoSizes = sizes.filter(size => size <= 256);
const header = Buffer.alloc(6 + 16 * icoSizes.length);
header.writeUInt16LE(1, 2); header.writeUInt16LE(icoSizes.length, 4);
let offset = header.length;
icoSizes.forEach((size, index) => {
  const at = 6 + index * 16, png = pngs.get(size);
  header[at] = header[at + 1] = size === 256 ? 0 : size;
  header.writeUInt16LE(1, at + 4); header.writeUInt16LE(32, at + 6);
  header.writeUInt32LE(png.length, at + 8); header.writeUInt32LE(offset, at + 12);
  offset += png.length;
});
await writeFile(join(assets, "qdownloadmanager.ico"), Buffer.concat([header, ...icoSizes.map(size => pngs.get(size))]));
if (process.platform !== "darwin") throw new Error("PNG/ICO generated; run on macOS with Xcode 26+ to regenerate the native icon.");
// A full, opaque native background lets macOS supply its own mask. Baking our
// transparent silhouette into a legacy ICNS caused a speckled bright rim when
// newer macOS versions reconstructed the icon's edge.
const nativeDocument = join(assets, "QDownloadManager.icon");
await mkdir(join(nativeDocument, "Assets"), { recursive: true });
const foreground = chromeSource.toString().replace(/  <path id="background"[\s\S]*?\/>\n/, "");
await writeFile(join(nativeDocument, "Assets", "arrow.svg"), foreground);
const temporary = await mkdtemp(join(tmpdir(), "qdm-icons-"));
try {
  execFileSync("xcrun", ["actool", nativeDocument, "--compile", temporary,
    "--platform", "macosx", "--minimum-deployment-target", "13.0",
    "--app-icon", "QDownloadManager", "--output-partial-info-plist", join(temporary, "icon-info.plist")], { stdio: "inherit" });
  await copyFile(join(temporary, "Assets.car"), join(assets, "Assets.car"));
  await copyFile(join(temporary, "QDownloadManager.icns"), join(assets, "qdownloadmanager.icns"));
} finally { await rm(temporary, { recursive: true, force: true }); }
console.log("Generated Qt, macOS, Windows, and Chrome icons from qdownloadmanager.svg");
