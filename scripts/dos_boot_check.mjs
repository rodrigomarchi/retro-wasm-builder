#!/usr/bin/env node
// Boots the DOS PC exactly as it ships — the v86 engine, our SeaBIOS and the
// hard disk's zstd parts — and checks what it says.
//
// The parts are read back from the folder the static host serves: each is
// decompressed (Node's zlib zstd) and laid end to end, which fails if a name
// is wrong, a part is missing or one does not unpack to a whole chunk. v86
// then boots that disk. Output is read two ways: the serial port (FDAUTO.BAT
// writes RHC-READY to COM1, a test script writes its results there) and the
// text screen, rebuilt from v86's screen-put-char events.
//
// Usage:
//   node scripts/dos_boot_check.mjs --game priv/static/arcade/freedos \
//     [--test-disk tmp/dos/runtest.img] [--expect test/dos/runtests/x.expected] \
//     [--screen-has "RetroHexChat"] [--screen-lacks "Invalid drive"] [--timeout 180]
//
// Exit 0 when every expectation holds, 1 otherwise; the serial log and the
// final screen are printed either way.

import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { createRequire } from "node:module";

function parseArgs(argv) {
  const opts = { screenHas: [], screenLacks: [], timeout: 180 };
  for (let i = 2; i < argv.length; i += 2) {
    const [key, value] = [argv[i], argv[i + 1]];
    if (key === "--game") opts.game = value;
    else if (key === "--test-disk") opts.testDisk = value;
    else if (key === "--expect") opts.expect = value;
    else if (key === "--screen-has") opts.screenHas.push(value);
    else if (key === "--screen-lacks") opts.screenLacks.push(value);
    else if (key === "--timeout") opts.timeout = Number(value);
    else throw new Error(`unknown argument ${key}`);
  }
  if (!opts.game) throw new Error("--game is required");
  return opts;
}

function readDisk(gameDir) {
  const disk = JSON.parse(fs.readFileSync(path.join(gameDir, "disk.json"), "utf8"));
  const dir = path.join(gameDir, path.dirname(disk.url));
  const bytes = Buffer.alloc(disk.size);
  for (let start = 0; start < disk.size; start += disk.chunk_size) {
    const name = `hda-${start}-${start + disk.chunk_size}.img.zst`;
    const part = zlib.zstdDecompressSync(fs.readFileSync(path.join(dir, name)));
    if (part.length !== disk.chunk_size) {
      throw new Error(`${name} unpacks to ${part.length} bytes, not ${disk.chunk_size}`);
    }
    part.copy(bytes, start);
  }
  return bytes;
}

function toArrayBuffer(buf) {
  return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
}

function expectedLines(file) {
  if (!file) return [];
  return fs.readFileSync(file, "utf8").split("\n").map((l) => l.trimEnd()).filter((l) => l !== "");
}

// Every expected line, in order, appears among the serial lines.
function inOrder(lines, expected) {
  let at = 0;
  for (const want of expected) {
    const found = lines.findIndex((l, i) => i >= at && l.trim() === want.trim());
    if (found < 0) return { ok: false, missing: want };
    at = found + 1;
  }
  return { ok: true };
}

async function main() {
  const opts = parseArgs(process.argv);
  const game = path.resolve(opts.game);
  const { V86 } = createRequire(import.meta.url)(path.join(game, "libv86.js"));

  const config = {
    wasm_path: path.join(game, "v86.wasm"),
    bios: { buffer: toArrayBuffer(fs.readFileSync(path.join(game, "seabios.bin"))) },
    vga_bios: { buffer: toArrayBuffer(fs.readFileSync(path.join(game, "vgabios.bin"))) },
    hda: { buffer: toArrayBuffer(readDisk(game)) },
    memory_size: 64 * 1024 * 1024,
    vga_memory_size: 8 * 1024 * 1024,
    acpi: false,
    fastboot: true,
    autostart: true,
    disable_speaker: true,
  };
  if (opts.testDisk) config.hdb = { buffer: toArrayBuffer(fs.readFileSync(opts.testDisk)) };

  const emulator = new V86(config);
  const screen = Array.from({ length: 50 }, () => Array(132).fill(" "));
  let serial = "";

  emulator.add_listener("screen-put-char", ([row, col, chr]) => {
    if (row < screen.length && col < screen[0].length) screen[row][col] = chr === 0 ? " " : String.fromCharCode(chr);
  });
  emulator.add_listener("serial0-output-byte", (byte) => {
    serial += String.fromCharCode(byte);
  });

  const expected = expectedLines(opts.expect);
  const doneMarker = opts.testDisk ? "RHC-DONE" : "RHC-READY";
  const started = Date.now();

  const finished = await new Promise((resolve) => {
    const timer = setInterval(() => {
      if (serial.includes(doneMarker)) {
        clearInterval(timer);
        // Let the last screen writes land before reading the screen.
        setTimeout(() => resolve(true), 1500);
      } else if (Date.now() - started > opts.timeout * 1000) {
        clearInterval(timer);
        resolve(false);
      }
    }, 250);
  });

  await emulator.stop();
  const screenText = screen.map((r) => r.join("").trimEnd()).join("\n").trimEnd();
  const lines = serial.split(/\r?\n/);
  const failures = [];

  if (!finished) failures.push(`no ${doneMarker} on the serial port within ${opts.timeout}s`);
  const order = inOrder(lines, expected);
  if (!order.ok) failures.push(`serial is missing, in order: ${JSON.stringify(order.missing)}`);
  for (const text of opts.screenHas) if (!screenText.includes(text)) failures.push(`screen lacks ${JSON.stringify(text)}`);
  for (const text of opts.screenLacks) if (screenText.includes(text)) failures.push(`screen shows ${JSON.stringify(text)}`);

  console.log(`--- serial (${((Date.now() - started) / 1000).toFixed(1)}s) ---\n${serial.trimEnd()}`);
  console.log(`--- screen ---\n${screenText}`);
  if (failures.length) {
    console.log(`--- FAILED ---\n${failures.join("\n")}`);
    process.exit(1);
  }
  console.log("--- OK ---");
  process.exit(0);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
