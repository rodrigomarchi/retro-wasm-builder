#!/usr/bin/env node
// Opens every program of the KolibriOS PC's catalogue (priv/kolibrios/programs.json)
// and photographs it, for the pass only eyes can do (does it open? does it
// draw?) and for the pictures the app's catalogue shows. Each program gets a
// fresh page, which boots the floppy; once the desktop has settled the
// program is started from RUN — Win+R (KolibriOS's hotkey, docs/Hot_Keys.txt),
// its path, Enter — sent through v86's own keyboard API, then the picture,
// after its wait. The report also says whether the program played sound
// (v86's Sound Blaster sent samples).
//
// Usage: node scripts/kolibrios_shots.mjs OUT_DIR [--base http://localhost:4001/kolibrios/] [--only id,id] [--settle 30] [--jobs 1] [--skip-done]
// Writes OUT_DIR/<id>.png and OUT_DIR/report.json. Needs `make serve`.

import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(path.join(here, "../../retro_hex_chat/e2e/package.json"));
const { chromium } = require("playwright");

function parseArgs(argv) {
  const opts = { base: "http://localhost:4001/kolibrios/", only: null, settle: 30, jobs: 1, skipDone: false };
  const rest = [];
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === "--base") opts.base = argv[++i];
    else if (argv[i] === "--only") opts.only = argv[++i].split(",");
    else if (argv[i] === "--settle") opts.settle = Number(argv[++i]);
    else if (argv[i] === "--jobs") opts.jobs = Number(argv[++i]);
    else if (argv[i] === "--skip-done") opts.skipDone = true;
    else rest.push(argv[i]);
  }
  if (rest.length !== 1) throw new Error("usage: kolibrios_shots.mjs OUT_DIR [--base URL] [--only ids]");
  opts.out = rest[0];
  return opts;
}

// Sends scancodes one group at a time, 150 ms apart.
async function keys(page, groups) {
  for (const codes of groups) {
    await page.evaluate((c) => window.rhcKolibrios.emulator.keyboard_send_scancodes(c), codes);
    await page.waitForTimeout(150);
  }
}

async function shoot(browser, base, program, out, settle) {
  const page = await browser.newPage({ viewport: { width: 1024, height: 768 } });
  const errors = [];
  page.on("pageerror", (error) => errors.push(error.message));
  await page.goto(`${base}index.html?embed=1`);
  await page.waitForFunction(() => window.rhcKolibrios, null, { timeout: 60_000 });
  await page.evaluate(() => window.rhcKolibrios.ready);
  // The desktop draws its icons, then keeps loading for half a minute.
  await page.waitForTimeout(settle * 1000);
  await page.evaluate(() => {
    window.rhcSound = 0;
    window.rhcKolibrios.emulator.add_listener("dac-send-data", () => { window.rhcSound++; });
  });
  // Win down, R down, R up, Win up: KolibriOS's RUN hotkey.
  await page.evaluate(() => window.rhcKolibrios.emulator.keyboard_send_scancodes([0xe0, 0x5b, 0x13, 0x93, 0xe0, 0xdb]));
  await page.waitForTimeout(2500);
  await page.evaluate((text) => window.rhcKolibrios.emulator.keyboard_send_text(text), program.run);
  await page.waitForTimeout(500);
  await page.evaluate(() => window.rhcKolibrios.emulator.keyboard_send_scancodes([0x1c, 0x9c]));
  // A program that is slow to open is given longer before RUN is closed.
  await page.waitForTimeout(program.delay || 2000);
  // RUN stays open behind the program: Alt+Tab brings it forward and
  // Alt+F4 closes it (docs/Hot_Keys.txt), which gives the program its focus
  // back. @TASKBAR reads these hotkeys by polling, so each key is held.
  await keys(page, [[0x38], [0x0f], [0x8f], [0xb8]]);
  await page.waitForTimeout(700);
  await keys(page, [[0x38], [0x3e], [0xbe], [0xb8]]);
  await page.waitForTimeout(700);
  for (const keys of program.keys || []) {
    await page.evaluate((text) => window.rhcKolibrios.emulator.keyboard_send_text(text), keys);
    await page.waitForTimeout(300);
  }
  await page.waitForTimeout(program.wait * 1000);
  const file = path.join(out, `${program.id}.png`);
  await page.locator("#screen_container canvas").screenshot({ path: file });
  const sound = await page.evaluate(() => window.rhcSound);
  await page.close();
  return { id: program.id, file, errors, sound };
}

async function main() {
  const opts = parseArgs(process.argv);
  const { programs: all } = JSON.parse(fs.readFileSync(path.join(here, "../priv/kolibrios/programs.json"), "utf8"));
  const programs = all.filter((p) => !opts.only || opts.only.includes(p.id));
  fs.mkdirSync(opts.out, { recursive: true });
  const browser = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] });
  const todo = programs.filter((p) => !opts.skipDone || !fs.existsSync(path.join(opts.out, `${p.id}.png`)));
  // Each program boots its own PC; a few run side by side, one core each.
  const report = [];
  const worker = async () => {
    for (let program = todo.shift(); program; program = todo.shift()) {
      const result = await shoot(browser, opts.base, program, opts.out, opts.settle);
      console.log(`${program.id}: ${result.errors.length ? result.errors.join("; ") : "ok"}${result.sound ? " (sound)" : ""}`);
      report.push(result);
    }
  };
  await Promise.all(Array.from({ length: opts.jobs }, worker));
  await browser.close();
  fs.writeFileSync(path.join(opts.out, "report.json"), JSON.stringify(report, null, 2));
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
