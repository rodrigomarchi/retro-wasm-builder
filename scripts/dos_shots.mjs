#!/usr/bin/env node
// Opens every graphical or full-screen program of the DOS PC and photographs
// it, for the compatibility pass that only eyes can do (does the game draw?
// does the GUI come up?). Each program gets a fresh PC: boot, CD to its folder,
// start it, wait, then a screenshot, the video mode v86 switched to, the last
// lines of the text screen and any emulator error on the console.
//
// Usage: node scripts/dos_shots.mjs OUT_DIR [--base http://localhost:4001/freedos/] [--only id,id]
// Writes OUT_DIR/<id>.png and OUT_DIR/report.json. Needs `make serve`.

import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(path.join(here, "../../retro_hex_chat/e2e/package.json"));
const { chromium } = require("playwright");

// id, folder to CD into ("" = stay at C:\), command, seconds to wait, keys after (optional)
export const PROGRAMS = [
  ["blkdrop", "C:\\GAMES\\BLKDROP", "BLKDROP", 8],
  ["dosdef", "C:\\GAMES\\DOSDEF", "DOSDEF", 8],
  ["eliza", "C:\\GAMES\\ELIZA", "ELIZA", 6],
  ["empong", "C:\\GAMES\\EMPONG", "EMPONG", 8],
  ["fmines", "C:\\GAMES\\FMINES", "FMINES", 12],
  ["gnuchess", "C:\\GAMES\\GNUCHESS", "GNUCHESS", 8],
  ["hangman", "C:\\GAMES\\HANGMAN", "HANGMAN", 6],
  ["ivan", "C:\\GAMES\\IVAN", "IVAN", 15],
  ["lincrawl", "C:\\GAMES\\LINCRAWL", "CRAWL", 10],
  ["liquiwar", "C:\\GAMES\\LIQUIWAR", "LWDOS", 15],
  ["mistral", "C:\\GAMES\\MISTRAL", "GAME", 12],
  ["nethack", "C:\\GAMES\\NETHACK", "NETHACK", 10],
  ["nge_nibb", "C:\\GAMES\\NGE_NIBB", "NIBBLES", 8],
  ["noudar", "C:\\GAMES\\NOUDAR", "NOUDAR", 12],
  ["qtetris", "C:\\GAMES\\QTETRIS", "QTETRIS", 12],
  ["row4", "C:\\GAMES\\ROW4", "ROW4T", 6],
  ["sayswho", "C:\\GAMES\\SAYSWHO", "SAYSWHO", 8],
  ["senet", "C:\\GAMES\\SENET", "SENET", 8],
  ["smiley", "C:\\GAMES\\SMILEY", "SMILEY", 8],
  ["sudoku86", "C:\\GAMES\\SUDOKU86", "SUDOKU86", 6],
  ["vitetris", "C:\\GAMES\\VITETRIS", "TETRIS", 8],
  ["zmiy", "C:\\GAMES\\ZMIY", "ZMIY", 6],
  ["opengem", "", "GEM", 25],
  ["dosshell", "", "DOSSHELL", 10],
  ["fdtui", "", "FDTUI", 10],
  ["doszip", "", "DZ", 8],
  ["grafx2", "", "GRAFX2", 15],
  ["imgedit", "", "IMGEDIT", 8],
  ["pgme", "", "PGM", 10],
  ["blocek", "C:\\APPS\\BLOCEK", "BLOCEK", 15],
  ["e3", "C:\\APPS\\E3", "E3", 6],
  ["elvis", "C:\\APPS\\ELVIS", "ELVIS", 6],
  ["fed", "C:\\APPS\\FED", "FED", 8],
  ["freemacs", "C:\\APPS\\EMACS", "EMACS", 8],
  ["mbedit", "C:\\APPS\\MBEDIT", "MBEDIT", 8],
  ["mined", "", "MINED", 6],
  ["msedit", "", "MSEDIT", 6],
  ["ospedit", "", "OSPEDIT", 8],
  ["pico", "", "PICO", 6],
  ["setedit", "", "SETEDIT", 15],
  ["tde", "", "TDER", 6],
  ["biew", "", "BIEW C:\\KERNEL.SYS", 8],
  ["hexed", "C:\\APPS\\DOSHEXED", "HEXED C:\\KERNEL.SYS", 6],
  ["uhex", "", "UHEX C:\\KERNEL.SYS", 6],
  ["vim", "", "VIM", 8],
  ["edit", "", "EDIT", 6],
  ["foxcalc", "", "FOXCALC", 6],
  ["foxtype", "", "FOXTYPE C:\\README.TXT", 6],
  ["mysysinf", "", "MYSYSINF", 6],
  ["fp", "", "FP", 15],
  ["rhide", "", "RHIDE", 15],
];

async function command(page, line) {
  await page.evaluate((t) => window.rhcDos.emulator.keyboard_send_text(t, 30), line + "\n");
  await page.waitForFunction(
    (typed) => {
      const rows = window.rhcDos.emulator.screen_adapter.get_text_screen().map((r) => r.trimEnd());
      const last = rows.filter((r) => r !== "").pop() || "";
      return /^[A-Z]:\\[^>]*>$/.test(last) && !last.endsWith(typed);
    },
    line,
    { timeout: 60000, polling: 250 },
  );
}

async function shoot(browser, base, out, [id, folder, cmd, wait]) {
  const page = await (await browser.newContext({ viewport: { width: 800, height: 520 } })).newPage();
  const errors = [];
  const modes = [];
  page.on("console", (m) => {
    const t = m.text();
    if (/panicked|Unimplemented|unreachable|abort/i.test(t)) errors.push(t.slice(0, 160));
  });
  page.on("pageerror", (e) => errors.push(String(e).slice(0, 160)));
  await page.exposeFunction("rhcMode", (m) => modes.push(m));
  try {
    await page.goto(base + "index.html?embed=1");
    await page.waitForFunction(() => window.rhcDos, null, { timeout: 60000 });
    await page.evaluate(() => window.rhcDos.emulator.add_listener("screen-set-size", (s) => window.rhcMode(s.join("x"))));
    await page.evaluate(() => window.rhcDos.ready);
    if (folder) await command(page, "CD " + folder);
    await page.evaluate((t) => window.rhcDos.emulator.keyboard_send_text(t, 30), cmd + "\n");
    await page.waitForTimeout(wait * 1000);
    await page.screenshot({ path: path.join(out, id + ".png") });
    const text = await page.evaluate(() => window.rhcDos.emulator.screen_adapter.get_text_screen().map((r) => r.trimEnd()).filter((r) => r).slice(-4));
    return { id, modes: [...new Set(modes)], errors, text };
  } catch (error) {
    return { id, modes, errors: [...errors, String(error).slice(0, 160)], text: [] };
  } finally {
    await page.context().close();
  }
}

const out = process.argv[2];
const arg = (name, fallback) => { const i = process.argv.indexOf(name); return i > 0 ? process.argv[i + 1] : fallback; };
const base = arg("--base", "http://localhost:4001/freedos/");
const only = arg("--only", null);
fs.mkdirSync(out, { recursive: true });
const list = only ? PROGRAMS.filter((p) => only.split(",").includes(p[0])) : PROGRAMS;

const browser = await chromium.launch({ headless: true });
const results = [];
const queue = [...list];
await Promise.all(Array.from({ length: 4 }, async () => {
  while (queue.length) {
    const program = queue.shift();
    const result = await shoot(browser, base, out, program);
    console.log(`${result.id.padEnd(10)} modes=${result.modes.join(",")} errors=${result.errors.length}`);
    results.push(result);
  }
}));
await browser.close();
fs.writeFileSync(path.join(out, "report.json"), JSON.stringify(results.sort((a, b) => a.id.localeCompare(b.id)), null, 2));
