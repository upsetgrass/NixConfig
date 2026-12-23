import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const footer = join(homedir(), ".pi/agent/npm/node_modules/pi-open-tui/extensions/open-tui/footer.ts");
if (!existsSync(footer)) process.exit(0);

// A separate open-tui footer segment would insert a “ · ” before the shortcut.
const level = 'theme.fg(effortColor(meta.effort), `${glyphs.thinking} ${meta.effort}`)';
const original = `modelParts.push(${level});`;
const patched = `modelParts.push(${level} + theme.fg("dim", " (Shift+Tab)"));`;
const source = readFileSync(footer, "utf8");
if (source.includes(original)) {
  writeFileSync(footer, source.replace(original, patched));
} else if (!source.includes(patched)) {
  console.warn("pi-open-tui: thinking level renderer changed; skipped shortcut hint");
}
