#!/usr/bin/env node
// Photographs every program of the Atari ST PC's catalogue
// (priv/atarist/programs.json), for the pass only eyes can do (does it
// start? does it draw?) and for the pictures the app's catalogue shows. Each
// program is its own floppy, which the page puts in drive A as the ST boots
// (`?disk=`): the picture is taken after the program's wait. "No disk" is the
// EmuTOS desktop.
//
// Usage: node scripts/atarist_shots.mjs OUT_DIR [--base http://localhost:4001/atarist/] [--only id,id] [--jobs 3]
// Writes OUT_DIR/<id>.png. Needs `make serve`.

import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(path.join(here, "../../retro_hex_chat/e2e/package.json"));
const { chromium } = require("playwright");

function parseArgs(argv) {
  const opts = { base: "http://localhost:4001/atarist/", only: null, jobs: 3 };
  const rest = [];
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === "--base") opts.base = argv[++i];
    else if (argv[i] === "--only") opts.only = argv[++i].split(",");
    else if (argv[i] === "--jobs") opts.jobs = Number(argv[++i]);
    else rest.push(argv[i]);
  }
  if (rest.length !== 1) throw new Error("usage: atarist_shots.mjs OUT_DIR [--base URL] [--only ids] [--jobs n]");
  opts.out = rest[0];
  return opts;
}

async function shoot(browser, base, program, out) {
  const page = await browser.newPage({ viewport: { width: 640, height: 400 } });
  const errors = [];
  page.on("pageerror", (error) => errors.push(error.message));
  await page.goto(`${base}index.html?embed=1${program.disk ? `&disk=${program.disk}` : ""}`);
  await page.waitForFunction(() => window.rhcAtarist, null, { timeout: 60_000 });
  await page.evaluate(() => window.rhcAtarist.ready);
  await page.waitForTimeout(program.wait * 1000);
  const file = path.join(out, `${program.id}.png`);
  await page.locator("#EstyJsOutput").screenshot({ path: file });
  await page.close();
  return { id: program.id, errors };
}

async function main() {
  const opts = parseArgs(process.argv);
  const { programs: all } = JSON.parse(fs.readFileSync(path.join(here, "../priv/atarist/programs.json"), "utf8"));
  const todo = all.filter((p) => !opts.only || opts.only.includes(p.id));
  fs.mkdirSync(opts.out, { recursive: true });
  const browser = await chromium.launch();
  const worker = async () => {
    for (let program = todo.shift(); program; program = todo.shift()) {
      const result = await shoot(browser, opts.base, program, opts.out);
      console.log(`${program.id}: ${result.errors.length ? result.errors.join("; ") : "ok"}`);
    }
  };
  await Promise.all(Array.from({ length: opts.jobs }, worker));
  await browser.close();
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
