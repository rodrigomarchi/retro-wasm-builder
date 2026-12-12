#!/usr/bin/env node
// Opens every program of the PDP-11 PC's catalogue (priv/pdp11/programs.json)
// on the real PC and photographs it, for the pass only eyes can do and for
// the pictures the app's catalogue shows; it also proves each program's quit
// keys bring back the shell. One PC per system: the page boots it and logs
// in as root (window.rhcPdp11.ready); then, program by program, the console
// is cleared, the command typed, the program's
// keys and wait, the picture, the quit keys, and `echo DONE<n>` must print
// its marker back.
//
// Usage: node scripts/pdp11_shots.mjs OUT_DIR [--base http://localhost:4001/pdp11/] [--only id,id]
// Writes OUT_DIR/<id>.png and OUT_DIR/report.json; exits 1 if a quit fails. Needs `make serve`.

import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(path.join(here, "../../retro_hex_chat/e2e/package.json"));
const { chromium } = require("playwright");

function parseArgs(argv) {
  const opts = { base: "http://localhost:4001/pdp11/", only: null };
  const rest = [];
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === "--base") opts.base = argv[++i];
    else if (argv[i] === "--only") opts.only = argv[++i].split(",");
    else rest.push(argv[i]);
  }
  if (rest.length !== 1) throw new Error("usage: pdp11_shots.mjs OUT_DIR [--base URL] [--only ids]");
  opts.out = rest[0];
  return opts;
}

async function runSystem(browser, base, system, programs, out) {
  const page = await browser.newPage({ viewport: { width: 1024, height: 640 } });
  await page.goto(`${base}index.html?embed=1&system=${system}`);
  await page.waitForFunction(() => window.rhcPdp11, null, { timeout: 60_000 });
  await page.evaluate(() => window.rhcPdp11.ready);
  await page.waitForTimeout(1500);
  const type = (text) => page.evaluate((t) => window.rhcPdp11.type(t), text);
  const report = [];
  for (const program of programs) {
    // The old lines are scrolled off the terminal's screen (newlines written
    // to the display only, as the emulator's own REBOOT button writes one)
    // and the console's scrollback is emptied: the picture shows only this
    // program.
    await page.evaluate(() => {
      for (let i = 0; i < 30; i++) vt52Write(0, 10);
      document.getElementById("tty0_textarea").value = "";
    });
    await type(program.command + "\r");
    await page.waitForTimeout(program.wait);
    for (const key of program.keys || []) {
      await type(key);
      await page.waitForTimeout(2500);
    }
    const file = path.join(out, `${program.id}.png`);
    await page.locator("#tty0_textarea").screenshot({ path: file });
    for (const key of program.quit) {
      await type(key);
      await page.waitForTimeout(2500);
    }
    const mark = `DONE${Math.floor(Math.random() * 1e6)}`;
    await type(`echo ${mark}\r`);
    const back = await page
      .waitForFunction((m) => window.rhcPdp11.screen().split(m).length > 2, mark, { timeout: 20_000, polling: 250 })
      .then(() => true)
      .catch(() => false);
    console.log(`${program.id}: ${back ? "ok" : "QUIT FAILED"}`);
    report.push({ id: program.id, file, back });
    if (!back) break;
  }
  await page.close();
  return report;
}

async function main() {
  const opts = parseArgs(process.argv);
  const { programs: all } = JSON.parse(fs.readFileSync(path.join(here, "../priv/pdp11/programs.json"), "utf8"));
  const programs = all.filter((p) => !opts.only || opts.only.includes(p.id));
  fs.mkdirSync(opts.out, { recursive: true });
  const browser = await chromium.launch();
  const systems = [...new Set(programs.map((p) => p.system))];
  const reports = await Promise.all(
    systems.map((system) => runSystem(browser, opts.base, system, programs.filter((p) => p.system === system), opts.out)),
  );
  await browser.close();
  const report = reports.flat();
  fs.writeFileSync(path.join(opts.out, "report.json"), JSON.stringify(report, null, 2));
  if (report.length !== programs.length || report.some((r) => !r.back)) process.exit(1);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
