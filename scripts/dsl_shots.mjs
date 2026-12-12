#!/usr/bin/env node
// Opens every program of the DSL PC's catalogue (priv/dsl/programs.json) and
// photographs it, for the pass only eyes can do (does it open? does it draw?)
// and for the pictures the app's catalogue shows. Each program gets a fresh
// page, which boots the CD (Enter skips the boot prompt); Dillo's welcome
// page is closed (Alt+F4) and, once the desktop has drawn its icons and
// settled a few seconds, an aterm is opened
// (Ctrl+Alt+Enter, JWM's own key, .jwmrc-keys), the program's menu command is
// typed into it under nohup and the aterm closed, then the picture, after
// its wait. Keys go through v86's own keyboard API.
//
// Usage: node scripts/dsl_shots.mjs OUT_DIR [--base http://localhost:4001/dsl/] [--only id,id] [--settle 5] [--jobs 1] [--skip-done]
// Writes OUT_DIR/<id>.png and OUT_DIR/report.json. Needs `make serve`.

import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(path.join(here, "../../retro_hex_chat/e2e/package.json"));
const { chromium } = require("playwright");

function parseArgs(argv) {
  const opts = { base: "http://localhost:4001/dsl/", only: null, settle: 5, jobs: 1, skipDone: false };
  const rest = [];
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === "--base") opts.base = argv[++i];
    else if (argv[i] === "--only") opts.only = argv[++i].split(",");
    else if (argv[i] === "--settle") opts.settle = Number(argv[++i]);
    else if (argv[i] === "--jobs") opts.jobs = Number(argv[++i]);
    else if (argv[i] === "--skip-done") opts.skipDone = true;
    else rest.push(argv[i]);
  }
  if (rest.length !== 1) throw new Error("usage: dsl_shots.mjs OUT_DIR [--base URL] [--only ids]");
  opts.out = rest[0];
  return opts;
}

// Sends scancodes one at a time, 80 ms apart: X reads held keys.
async function keys(page, codes) {
  for (const code of codes) {
    await page.evaluate((c) => window.rhcDsl.emulator.keyboard_send_scancodes([c]), code);
    await page.waitForTimeout(80);
  }
}

const ENTER = [0x1c, 0x9c];
const ALT_F4 = [0x38, 0x3e, 0xbe, 0xb8];
const CTRL_ALT_ENTER = [0x1d, 0x38, 0x1c, 0x9c, 0xb8, 0x9d];

async function shoot(browser, base, program, out, settle) {
  const page = await browser.newPage({ viewport: { width: 1024, height: 768 } });
  const errors = [];
  page.on("pageerror", (error) => errors.push(error.message));
  await page.goto(`${base}index.html?embed=1`);
  await page.waitForFunction(() => window.rhcDsl, null, { timeout: 60_000 });
  await keys(page, ENTER);
  // Dillo's welcome page comes up first and covers the desktop's icons,
  // which come last: while its grey is in the corner it is closed
  // (Alt+F4); the PC is ready once the ATerm icon is drawn there.
  const corner = () => page.evaluate(() => {
    const canvas = document.querySelector("#screen_container canvas");
    if (!canvas || canvas.width < 1024) return "booting";
    const [r, g, b] = canvas.getContext("2d").getImageData(20, 20, 1, 1).data;
    if (r === 192 && g === 192 && b === 192) return "dillo";
    if (r + g + b < 30 || (r > 100 && r < 160 && g > 55 && g < 95 && b > 30 && b < 65)) return "empty";
    return "icon";
  });
  for (let state = await corner(), waited = 0; state !== "icon"; state = await corner(), waited++) {
    if (waited > 300) throw new Error(`${program.id}: the desktop never drew its icons`);
    if (state === "dillo") await keys(page, ALT_F4);
    await page.waitForTimeout(state === "dillo" ? 3000 : 1000);
  }
  await page.waitForTimeout(settle * 1000);
  await page.evaluate(() => {
    window.rhcSound = 0;
    window.rhcDsl.emulator.add_listener("dac-send-data", () => { window.rhcSound++; });
  });
  if (program.command) {
    await keys(page, CTRL_ALT_ENTER);
    await page.waitForTimeout(3000);
    const line = `nohup ${program.command} >/dev/null 2>&1 & sleep 1; exit`;
    await page.evaluate((text) => window.rhcDsl.emulator.keyboard_send_text(text), line);
    await page.waitForTimeout(300);
    await keys(page, ENTER);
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
  const { programs: all } = JSON.parse(fs.readFileSync(path.join(here, "../priv/dsl/programs.json"), "utf8"));
  const programs = all.filter((p) => !opts.only || opts.only.includes(p.id));
  fs.mkdirSync(opts.out, { recursive: true });
  const browser = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] });
  const todo = programs.filter((p) => !opts.skipDone || !fs.existsSync(path.join(opts.out, `${p.id}.png`)));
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
