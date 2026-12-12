#!/usr/bin/env node
// Installs ReactOS on an empty hard disk in v86, from the remastered boot
// CD whose unattended setup needs nobody at the keyboard
// (`Reactos.Setup.remaster!/3`): text-mode Setup, a reboot, the graphical
// stage, a reboot, the first logon.
//
// The first logon's command writes RHC-READY on COM2, waits half a minute
// for ReactOS to write its caches to the disk, then RHC-FLUSHED: the disk,
// an in-memory buffer here, is written to --out at that moment. COM1
// carries the kernel's debug log during Setup, printed on failure.
//
// Usage:
//   node scripts/reactos_install.mjs --engine DIR --cd reactos.iso --out disk.img \
//     [--size-mb 1024] [--timeout 900]
// DIR holds libv86.js, v86.wasm, seabios.bin and vgabios.bin.
// Exit 0 when the disk is written; 1 on timeout.

import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";

function parseArgs(argv) {
  const opts = { sizeMb: 1024, timeout: 900 };
  for (let i = 2; i < argv.length; i += 2) {
    const [key, value] = [argv[i], argv[i + 1]];
    if (key === "--engine") opts.engine = value;
    else if (key === "--cd") opts.cd = value;
    else if (key === "--out") opts.out = value;
    else if (key === "--size-mb") opts.sizeMb = Number(value);
    else if (key === "--timeout") opts.timeout = Number(value);
    else throw new Error(`unknown argument ${key}`);
  }
  if (!opts.engine || !opts.cd || !opts.out) throw new Error("--engine, --cd and --out are required");
  return opts;
}

const opts = parseArgs(process.argv);
const engine = path.resolve(opts.engine);
const { V86 } = createRequire(import.meta.url)(path.join(engine, "libv86.js"));
const toArrayBuffer = (buf) => buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
const disk = new ArrayBuffer(opts.sizeMb * 1024 * 1024);
const started = Date.now();
const log = (message) => console.log(`[${((Date.now() - started) / 1000).toFixed(0)}s] ${message}`);

const emulator = new V86({
  wasm_path: path.join(engine, "v86.wasm"),
  bios: { buffer: toArrayBuffer(fs.readFileSync(path.join(engine, "seabios.bin"))) },
  vga_bios: { buffer: toArrayBuffer(fs.readFileSync(path.join(engine, "vgabios.bin"))) },
  hda: { buffer: disk },
  cdrom: { buffer: toArrayBuffer(fs.readFileSync(opts.cd)) },
  memory_size: 512 * 1024 * 1024,
  vga_memory_size: 8 * 1024 * 1024,
  acpi: true,
  uart1: true,
  autostart: true,
  disable_speaker: true,
  screen_dummy: true,
});

let com1 = "";
let com2 = "";
let done = false;

emulator.add_listener("serial0-output-byte", (byte) => {
  com1 += String.fromCharCode(byte);
  if (com1.length > 200_000) com1 = com1.slice(-100_000);
});

emulator.add_listener("serial1-output-byte", (byte) => {
  com2 += String.fromCharCode(byte);
  if (byte === 10) log(`COM2: ${com2.trimEnd().split("\n").pop()}`);
  if (done || !com2.includes("RHC-FLUSHED")) return;
  done = true;
  emulator.stop();
  fs.writeFileSync(opts.out, Buffer.from(disk));
  log(`installed; disk written to ${opts.out}`);
  process.exit(0);
});

setTimeout(() => {
  log(`no RHC-FLUSHED on COM2 within ${opts.timeout}s; the end of COM1:`);
  console.log(com1.split("\n").slice(-30).join("\n"));
  process.exit(1);
}, opts.timeout * 1000);
