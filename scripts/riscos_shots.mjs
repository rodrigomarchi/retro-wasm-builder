#!/usr/bin/env node
// Opens every program of the RISC OS PC's catalogue (priv/riscos/programs.json)
// and photographs it, for the pass only eyes can do (does it open? does it
// draw?) and for the pictures the app's catalogue shows. Each program gets a
// fresh page, which boots RISC OS; once the desktop has settled the program
// is started from the command line — F12 (RISC OS's ShellCLI), its
// `Filer_Run` command, Return, Return again back to the desktop — and, since
// a RISC OS application starts as an icon on the icon bar, the icon it added
// is clicked to open its window (found by comparing the bar before and after).
//
// RPCEmu reads its keyboard by polling: every key is held a moment, and
// shifted characters are typed with Shift held.
//
// Usage: node scripts/riscos_shots.mjs OUT_DIR [--base http://localhost:4001/riscos/] [--only id,id] [--jobs 1] [--skip-done]
// Writes OUT_DIR/<id>.png and OUT_DIR/report.json. Needs `make serve`.

import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(path.join(here, "../../retro_hex_chat/e2e/package.json"));
const { chromium } = require("playwright");

const SHIFTED = { "$": "Digit4", "!": "Digit1", ":": "Semicolon", "_": "Minus", "<": "Comma", ">": "Period", "^": "Digit6" };
// The PC's screen in the 1100x900 page: the icon bar's strip.
const BAR = { x: 150, y: 698, width: 800, height: 62 };

function parseArgs(argv) {
  const opts = { base: "http://localhost:4001/riscos/", only: null, settle: 50, jobs: 1, skipDone: false };
  const rest = [];
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === "--base") opts.base = argv[++i];
    else if (argv[i] === "--only") opts.only = argv[++i].split(",");
    else if (argv[i] === "--settle") opts.settle = Number(argv[++i]);
    else if (argv[i] === "--jobs") opts.jobs = Number(argv[++i]);
    else if (argv[i] === "--skip-done") opts.skipDone = true;
    else rest.push(argv[i]);
  }
  if (rest.length !== 1) throw new Error("usage: riscos_shots.mjs OUT_DIR [--base URL] [--only ids] [--jobs n]");
  opts.out = rest[0];
  return opts;
}

async function hold(page, code) {
  await page.keyboard.down(code);
  await page.waitForTimeout(70);
  await page.keyboard.up(code);
  await page.waitForTimeout(50);
}

// RPCEmu follows the pointer and polls its buttons: the pointer is moved,
// given time to arrive, and the button held a moment.
async function click(page, x, y) {
  await page.mouse.move(x, y, { steps: 5 });
  await page.waitForTimeout(400);
  await page.mouse.down();
  await page.waitForTimeout(150);
  await page.mouse.up();
  await page.waitForTimeout(400);
}

async function typeHeld(page, text) {
  for (const ch of text) {
    if (SHIFTED[ch]) {
      await page.keyboard.down("Shift");
      await hold(page, SHIFTED[ch]);
      await page.keyboard.up("Shift");
    } else if (/[A-Z]/.test(ch)) {
      await page.keyboard.down("Shift");
      await hold(page, "Key" + ch);
      await page.keyboard.up("Shift");
    } else if (/[a-z]/.test(ch)) await hold(page, "Key" + ch.toUpperCase());
    else if (/[0-9]/.test(ch)) await hold(page, "Digit" + ch);
    else if (ch === " ") await hold(page, "Space");
    else if (ch === ".") await hold(page, "Period");
    else if (ch === "-") await hold(page, "Minus");
    else throw new Error(`no key for ${JSON.stringify(ch)}`);
  }
}

// The x of the icon-bar column that changed the most between two pictures
// of the bar, or null when nothing did; compared in the page, which decodes
// PNGs itself.
async function newIconX(page, before, after) {
  return page.evaluate(async ([a64, b64]) => {
    const pixels = async (b64) => {
      const bitmap = await createImageBitmap(await (await fetch("data:image/png;base64," + b64)).blob());
      const canvas = new OffscreenCanvas(bitmap.width, bitmap.height);
      const ctx = canvas.getContext("2d");
      ctx.drawImage(bitmap, 0, 0);
      return ctx.getImageData(0, 0, bitmap.width, bitmap.height);
    };
    const [a, b] = [await pixels(a64), await pixels(b64)];
    let best = null;
    let bestScore = 0;
    for (let x = 0; x < a.width; x++) {
      let score = 0;
      for (let y = 0; y < a.height; y++) {
        const i = (y * a.width + x) * 4;
        const d = Math.abs(a.data[i] - b.data[i]) + Math.abs(a.data[i + 1] - b.data[i + 1]) + Math.abs(a.data[i + 2] - b.data[i + 2]);
        if (d > 60) score++;
      }
      if (score > bestScore) { bestScore = score; best = x; }
    }
    return bestScore > 4 ? best : null;
  }, [before.toString("base64"), after.toString("base64")]);
}

async function shoot(browser, base, program, out, settle) {
  const page = await browser.newPage({ viewport: { width: 1100, height: 900 } });
  const errors = [];
  page.on("pageerror", (error) => errors.push(error.message));
  await page.goto(`${base}index.html?embed=1`);
  await page.waitForFunction(() => window.rhcRiscos, null, { timeout: 120_000 });
  await page.evaluate(() => window.rhcRiscos.ready);
  await page.waitForTimeout(settle * 1000);
  await click(page, 550, 400);
  const before = await page.screenshot({ clip: BAR });

  await hold(page, "F12");
  await page.waitForTimeout(1500);
  await typeHeld(page, program.run);
  await hold(page, "Enter");
  await page.waitForTimeout(3000);
  await hold(page, "Enter");
  await page.waitForTimeout(program.delay || 4000);

  // A program that waits on the icon bar opens its window from there.
  let clicked = null;
  if (program.click !== false) {
    const x = await newIconX(page, before, await page.screenshot({ clip: BAR }));
    if (x !== null) {
      clicked = BAR.x + x;
      await click(page, clicked, BAR.y + 20);
    }
  }
  for (const keys of program.keys || []) {
    await typeHeld(page, keys);
    await page.waitForTimeout(300);
  }
  await page.waitForTimeout((program.wait || 3) * 1000);
  const file = path.join(out, `${program.id}.png`);
  // The emulated screen alone: RISC OS's 800x600 below RPCEmu's own menu bar.
  await page.screenshot({ path: file, clip: { x: 150, y: 162, width: 800, height: 600 } });
  await page.close();
  return { id: program.id, file, errors, clicked };
}

async function main() {
  const opts = parseArgs(process.argv);
  const { programs: all } = JSON.parse(fs.readFileSync(path.join(here, "../priv/riscos/programs.json"), "utf8"));
  const programs = all.filter((p) => !opts.only || opts.only.includes(p.id));
  fs.mkdirSync(opts.out, { recursive: true });
  const todo = programs.filter((p) => !opts.skipDone || !fs.existsSync(path.join(opts.out, `${p.id}.png`)));
  const browser = await chromium.launch();
  const report = [];
  const worker = async () => {
    for (let program = todo.shift(); program; program = todo.shift()) {
      const result = await shoot(browser, opts.base, program, opts.out, opts.settle);
      console.log(`${program.id}: ${result.errors.length ? result.errors.join("; ") : "ok"}${result.clicked ? ` (icon at ${result.clicked})` : ""}`);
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
