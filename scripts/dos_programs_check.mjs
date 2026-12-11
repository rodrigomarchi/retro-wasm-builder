#!/usr/bin/env node
// Proves, on the real PC, what the DOS Prompt's catalogue tells people: that
// every program in priv/dos/programs.json starts with its command and that
// its quit keys bring the PC back to C:\>.
//
// The PC is the built page (make serve, port 4001), in a browser. For each
// program it types the folder change and the command, waits, types the quit
// sequence, then `ECHO RHC-BACK-<id> > COM1`. Only DOS itself can run that
// line, so the marker on the serial port means the program really quit; a
// program still running just swallows the letters. A program that fails is
// followed by a restart of the PC, so the next one starts clean.
//
// The marker alone would pass a program that never ran: DOS answers a wrong
// command with "Bad command or filename" and stays at the prompt, where the
// quit keys do no harm. So the screen is read once the program has had its
// time: a DOS error there fails it, and a program with `expect` (a compiler's
// program, an interpreter's demo) must show that text.
//
// A program may also carry `setup` lines typed first (a sample source made
// with ECHO), `after` lines typed once it has run (the program it compiled)
// and a `demo` typed into it (an interpreter's first line), so the proof and
// the picture show it doing its work.
//
// A program may list `variants`: more games behind one sheet (the Kroz
// series, Zork I to III), each its own command and title, inheriting the rest
// (wait, quit, expect) unless it overrides it. Each variant is proved like a
// program; only the sheet's own command is photographed.
//
// A sequence is plain text plus tokens: {ESC} {ENTER} {TAB} {SPACE}
// {F1}..{F12} {UP} {DOWN} {LEFT} {RIGHT} {ALT+<key>} {CTRL+<key>}
// {CTRLSHIFT+<key>} (GW-BASIC's Break), {HOLD<ms>+<key>} (a key held down that
// long), {SCROLLLOCK} (Sopwith's Break), {WAIT<ms>}, and for a program left with the mouse (OpenGEM's File menu)
// {POINT x y}, {MOVE x y} and {CLICK}: the PC's pointer moves by how far the
// mouse moves, so POINT sweeps it to the screen's corner first, then brings it
// to x, y; MOVE goes straight on from where it is (down an open menu).
//
// With --shots <dir> it also takes each program's picture while it runs
// (<dir>/<id>.png, the PC's screen alone): the catalogue's pictures are the
// programs as this proof saw them.
//
// To find a new program's start and quit keys first, --steps types each
// sequence given after it and photographs the screen after each one
// (tmp/dos/steps/NN.png), printing the screen's last lines:
//   node scripts/dos_programs_check.mjs --steps 'ZZT{ENTER}' '{WAIT5000}' K C '{ESC}' Q Y
//
// Usage:
//   node scripts/dos_programs_check.mjs [--base http://localhost:4001/freedos/] [--only id,id] [--shots dir]
//
// Exit 0 when every program with a quit sequence came back, 1 otherwise.

import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), "..");
const require = createRequire(path.join(ROOT, "..", "retro_hex_chat", "e2e", "package.json"));
const { chromium } = require("playwright");

const arg = (name, fallback) => {
  const i = process.argv.indexOf(name);
  return i > 0 ? process.argv[i + 1] : fallback;
};
const base = arg("--base", "http://localhost:4001/freedos/");
const only = arg("--only", null)?.split(",");
const shots = arg("--shots", null);
if (shots) fs.mkdirSync(shots, { recursive: true });

// Set 1 make codes; a release is the code with the high bit set.
const CODES = {
  ALT: [0x38], SCROLLLOCK: [0x46], BREAK: [0xe0, 0x46], ESC: [0x01], ENTER: [0x1c], TAB: [0x0f], SPACE: [0x39], BACKSPACE: [0x0e],
  F1: [0x3b], F2: [0x3c], F3: [0x3d], F4: [0x3e], F5: [0x3f], F6: [0x40],
  F7: [0x41], F8: [0x42], F9: [0x43], F10: [0x44], F11: [0x57], F12: [0x58],
  UP: [0xe0, 0x48], DOWN: [0xe0, 0x50], LEFT: [0xe0, 0x4b], RIGHT: [0xe0, 0x4d],
};
const KEYS = "1234567890-=".split("").map((k, i) => [k, 0x02 + i])
  .concat("qwertyuiop".split("").map((k, i) => [k, 0x10 + i]))
  .concat("asdfghjkl".split("").map((k, i) => [k, 0x1e + i]))
  .concat("zxcvbnm".split("").map((k, i) => [k, 0x2c + i]));
for (const [k, code] of KEYS) CODES[k.toUpperCase()] = [code];

// The US keyboard's symbols: the key, and whether Shift is held for it.
const SYMBOLS = {
  "-": [0x0c, false], "=": [0x0d, false], "[": [0x1a, false], "]": [0x1b, false],
  ";": [0x27, false], "'": [0x28, false], "`": [0x29, false], "\\": [0x2b, false],
  ",": [0x33, false], ".": [0x34, false], "/": [0x35, false],
  "!": [0x02, true], "@": [0x03, true], "#": [0x04, true], "$": [0x05, true], "%": [0x06, true],
  "^": [0x07, true], "&": [0x08, true], "*": [0x09, true], "(": [0x0a, true], ")": [0x0b, true],
  "_": [0x0c, true], "+": [0x0d, true], "{": [0x1a, true], "}": [0x1b, true], ":": [0x27, true],
  '"': [0x28, true], "~": [0x29, true], "|": [0x2b, true], "<": [0x33, true], ">": [0x34, true],
  "?": [0x35, true],
};

const press = (codes) => [...codes, ...(codes.length === 2 ? [codes[0], codes[1] | 0x80] : [codes[0] | 0x80])];

function tokens(sequence) {
  const out = [];
  // A brace that opens no token (C's "{ ... }") is text like any other.
  const re = /\{([A-Z][A-Z0-9+ ]*)\}|(\{|[^{]+)/g;
  let m;
  while ((m = re.exec(sequence))) {
    if (m[2]) out.push({ text: m[2] });
    else if (m[1].startsWith("WAIT")) out.push({ wait: Number(m[1].slice(4)) });
    else if (m[1].startsWith("POINT ")) out.push({ point: m[1].slice(6).split(" ").map(Number) });
    else if (m[1].startsWith("MOVE ")) out.push({ move: m[1].slice(5).split(" ").map(Number) });
    else if (m[1] === "CLICK") out.push({ click: true });
    else {
      const [mod, key] = m[1].includes("+") ? m[1].split("+") : [null, m[1]];
      const codes = CODES[key];
      if (!codes) throw new Error(`unknown key {${m[1]}}`);
      if (mod === "ALT") out.push({ codes: [0x38, ...press(codes), 0xb8] });
      else if (mod === "CTRL") out.push({ codes: [0x1d, ...press(codes), 0x9d] });
      else if (mod === "CTRLSHIFT") out.push({ codes: [0x1d, 0x2a, ...press(codes), 0xaa, 0x9d] });
      else if (mod && mod.startsWith("HOLD")) {
        // Held down, then let go: a game that reads which keys are down
        // (Sopwith) misses a press and release that land between two looks.
        const up = codes.length === 2 ? [codes[0], codes[1] | 0x80] : [codes[0] | 0x80];
        out.push({ codes }, { wait: Number(mod.slice(4)) }, { codes: up });
      } else if (mod) throw new Error(`unknown modifier ${mod}`);
      else out.push({ codes: press(codes) });
    }
  }
  return out;
}

// Text is typed key by key as scancodes, the way a person types (Shift for
// capitals and symbols): some programs never see a letter sent by
// keyboard_send_text, and through it a "(" arrives as "9".
function keystrokes(text) {
  const out = [];
  for (const ch of text) {
    if (ch === "\n") out.push({ codes: press(CODES.ENTER) });
    else if (ch === " ") out.push({ codes: press(CODES.SPACE) });
    else if (/[a-z0-9]/.test(ch)) out.push({ codes: press(CODES[ch.toUpperCase()]) });
    else if (/[A-Z]/.test(ch)) out.push({ codes: [0x2a, ...press(CODES[ch]), 0xaa] });
    else if (SYMBOLS[ch]) {
      const [code, shift] = SYMBOLS[ch];
      out.push({ codes: shift ? [0x2a, code, code | 0x80, 0xaa] : [code, code | 0x80] });
    } else throw new Error(`no key for ${JSON.stringify(ch)}`);
  }
  return out;
}

async function type(page, sequence) {
  for (const t of tokens(sequence).flatMap((t) => (t.text ? keystrokes(t.text) : [t]))) {
    if (t.wait) await page.waitForTimeout(t.wait);
    else if (t.point) {
      await page.mouse.move(400, 260);
      for (let i = 1; i <= 20; i++) await page.mouse.move(400 - i * 20, 260 - i * 13);
      await page.mouse.move(0, 0, { steps: 10 });
      await page.waitForTimeout(300);
      await page.mouse.move(t.point[0], t.point[1], { steps: 10 });
      await page.waitForTimeout(800);
    } else if (t.move) {
      await page.mouse.move(t.move[0], t.move[1], { steps: 10 });
      await page.waitForTimeout(800);
    } else if (t.click) {
      await page.mouse.down();
      await page.waitForTimeout(150);
      await page.mouse.up();
    }
    else if (t.text) await page.evaluate((s) => window.rhcDos.emulator.keyboard_send_text(s, 40), t.text);
    else await page.evaluate((c) => window.rhcDos.emulator.keyboard_send_scancodes(c, 40), t.codes);
    await page.waitForTimeout(60);
  }
  await page.waitForTimeout(300);
}

async function boot(page) {
  await page.goto(base + "index.html?embed=1");
  await page.waitForFunction(() => window.rhcDos, null, { timeout: 60000 });
  await page.evaluate(() => {
    window.rhcSerial = "";
    window.rhcDos.emulator.add_listener("serial0-output-byte", (b) => (window.rhcSerial += String.fromCharCode(b)));
  });
  await page.evaluate(() => window.rhcDos.ready);
}

// FreeCOM's own words (it writes "filename" as one word).
const DOS_ERRORS = ["Bad command or filename", "Invalid directory"];

function screenText(page) {
  return page.evaluate(() => window.rhcDos.emulator.screen_adapter.get_text_screen().join("\n"));
}

async function check(page, program) {
  const marker = `RHC-BACK-${program.id.toUpperCase()}`;
  for (const line of program.setup || []) await type(page, `${line}\n`);
  const start = program.folder ? `CD ${program.folder}\n${program.command}\n` : `${program.command}\n`;
  await type(page, start);
  await page.waitForTimeout((program.wait || 6) * 1000);
  for (const line of program.after || []) {
    await type(page, `${line}\n`);
    await page.waitForTimeout(2000);
  }
  if (program.demo) {
    await type(page, program.demo);
    await page.waitForTimeout(1500);
  }
  const shown = await screenText(page);
  const error = DOS_ERRORS.find((e) => shown.includes(e));
  if (error) return `DOS said "${error}"`;
  if (program.expect && !shown.includes(program.expect)) return `"${program.expect}" never showed`;
  if (shots && !program.variantOf) await page.screenshot({ path: path.join(shots, `${program.id}.png`) });
  await type(page, program.quit.sequence);
  // Leaving a graphics mode, fading out, freeing memory: some programs take
  // seconds to give the prompt back, and letters typed before are lost.
  await page.waitForTimeout(4000);
  await type(page, `\nCD \\\nECHO ${marker} > COM1\n`);
  try {
    // The whole line: RHC-BACK-FP must not pass on RHC-BACK-FPC's marker.
    // ECHO keeps the space before ">": lines are compared trimmed.
    await page.waitForFunction((m) => window.rhcSerial.split(/\r?\n/).some((l) => l.trim() === m), marker, {
      timeout: 20000,
    });
    return null;
  } catch {
    return "never came back to C:\\>";
  }
}

if (process.argv.includes("--steps")) {
  const dir = path.join(ROOT, "tmp", "dos", "steps");
  fs.rmSync(dir, { recursive: true, force: true });
  fs.mkdirSync(dir, { recursive: true });
  const browser = await chromium.launch();
  const page = await (await browser.newContext({ viewport: { width: 800, height: 520 } })).newPage();
  await boot(page);
  const sequences = process.argv.slice(process.argv.indexOf("--steps") + 1);
  for (const [i, sequence] of sequences.entries()) {
    await type(page, sequence);
    await page.waitForTimeout(2500);
    await page.screenshot({ path: path.join(dir, `${String(i).padStart(2, "0")}.png`) });
    const lines = (await screenText(page)).split("\n").filter((l) => l.trim());
    console.log(`${i} ${sequence}: ${lines.slice(-3).map((l) => l.trim()).join(" | ")}`);
  }
  await browser.close();
  process.exit(0);
}

const catalogue = JSON.parse(fs.readFileSync(path.join(ROOT, "priv/dos/programs.json"), "utf8"));
// A program that returns by itself (a compiler) has an empty sequence: the
// marker then proves it came back alone. One with no keyboard way out
// declares how it is left instead (`quit.manual`, OpenGEM's mouse menu); its
// sheet says so, and it is listed, not failed.
const expand = (p) => [
  p,
  ...(p.variants || []).map((v) => ({
    ...p,
    variants: undefined,
    ...v,
    id: `${p.id}-${v.command.toLowerCase()}`,
    variantOf: p.id,
  })),
];
const selected = catalogue.programs.filter((p) => !only || only.includes(p.id)).flatMap(expand);
const programs = selected.filter((p) => p.quit && !p.quit.manual);
const declared = selected.filter((p) => p.quit && p.quit.manual);
const skipped = selected.filter((p) => !p.quit);

const browser = await chromium.launch();
const page = await (await browser.newContext({ viewport: { width: 800, height: 520 } })).newPage();
await boot(page);

const failed = [];
for (const program of programs) {
  const problem = await check(page, program);
  const ok = problem === null;
  console.log(`${ok ? "OK  " : "FAIL"} ${program.id.padEnd(10)} ${program.command}  quit: ${program.quit.sequence || "(by itself)"}${ok ? "" : `  — ${problem}`}`);
  if (!ok) {
    failed.push(program.id);
    await page.screenshot({ path: path.join(ROOT, "tmp", "dos", `quit-${program.id}.png`) });
    await boot(page);
  }
}
// A declared program cannot be left by keyboard: with --shots it is started
// and photographed all the same, then the PC is switched on again.
if (shots) {
  for (const program of declared.filter((p) => !p.variantOf)) {
    const start = program.folder ? `CD ${program.folder}\n${program.command}\n` : `${program.command}\n`;
    await type(page, start);
    await page.waitForTimeout((program.wait || 6) * 1000);
    if (program.demo) {
      await type(page, program.demo);
      await page.waitForTimeout(1500);
    }
    await page.screenshot({ path: path.join(shots, `${program.id}.png`) });
    console.log(`shot ${program.id} (declared, the PC restarts after it)`);
    await boot(page);
  }
}
await browser.close();

console.log(`\n${programs.length - failed.length}/${programs.length} came back to C:\\>`);
for (const p of declared) console.log(`declared ${p.id}: ${p.quit.manual}`);
if (skipped.length) console.log(`not checked (no quit entry): ${skipped.map((p) => p.id).join(" ")}`);
if (failed.length) {
  console.log(`failed: ${failed.join(" ")} (screens in tmp/dos/quit-<id>.png)`);
  process.exit(1);
}
