#!/usr/bin/env node
// Opens every program of the ReactOS PC's catalogue (priv/reactos/programs.json)
// and photographs it, for the pass only eyes can do (does it open? does it
// draw?) and for the pictures the app's catalogue shows. Each program gets a
// fresh page, which restores the saved desktop; the program is started from
// the Run box — Win+R (ReactOS Explorer's hotkey), its command, Enter — sent
// through v86's own keyboard API, then the picture, after its wait.
//
// Usage: node scripts/reactos_shots.mjs OUT_DIR [--base http://localhost:4001/reactos/] [--only id,id]
// Writes OUT_DIR/<id>.png and OUT_DIR/report.json. Needs `make serve`.

import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(path.join(here, "../../retro_hex_chat/e2e/package.json"));
const { chromium } = require("playwright");

function parseArgs(argv) {
  const opts = { base: "http://localhost:4001/reactos/", only: null };
  const rest = [];
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === "--base") opts.base = argv[++i];
    else if (argv[i] === "--only") opts.only = argv[++i].split(",");
    else rest.push(argv[i]);
  }
  if (rest.length !== 1) throw new Error("usage: reactos_shots.mjs OUT_DIR [--base URL] [--only ids]");
  opts.out = rest[0];
  return opts;
}

async function shoot(browser, base, program, out) {
  const page = await browser.newPage({ viewport: { width: 800, height: 600 } });
  const errors = [];
  page.on("pageerror", (error) => errors.push(error.message));
  await page.goto(`${base}index.html?embed=1`);
  await page.waitForFunction(() => window.rhcReactos, null, { timeout: 60_000 });
  await page.evaluate(() => window.rhcReactos.ready);
  await page.waitForTimeout(3000);
  // Win down, R down, R up, Win up: Explorer's Run hotkey.
  await page.evaluate(() => window.rhcReactos.emulator.keyboard_send_scancodes([0xe0, 0x5b, 0x13, 0x93, 0xe0, 0xdb]));
  await page.waitForTimeout(2500);
  await page.evaluate((text) => window.rhcReactos.emulator.keyboard_send_text(text), program.run);
  await page.waitForTimeout(500);
  await page.evaluate(() => window.rhcReactos.emulator.keyboard_send_scancodes([0x1c, 0x9c]));
  await page.waitForTimeout(program.wait * 1000);
  const file = path.join(out, `${program.id}.png`);
  await page.locator("#screen_container canvas").screenshot({ path: file });
  await page.close();
  return { id: program.id, file, errors };
}

async function main() {
  const opts = parseArgs(process.argv);
  const { programs: all } = JSON.parse(fs.readFileSync(path.join(here, "../priv/reactos/programs.json"), "utf8"));
  const programs = all.filter((p) => !opts.only || opts.only.includes(p.id));
  fs.mkdirSync(opts.out, { recursive: true });
  const browser = await chromium.launch();
  const report = [];
  for (const program of programs) {
    const result = await shoot(browser, opts.base, program, opts.out);
    console.log(`${program.id}: ${result.errors.length ? result.errors.join("; ") : "ok"}`);
    report.push(result);
  }
  await browser.close();
  fs.writeFileSync(path.join(opts.out, "report.json"), JSON.stringify(report, null, 2));
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
