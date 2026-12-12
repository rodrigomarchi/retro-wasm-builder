#!/usr/bin/env node
// Boots the ReactOS PC once, exactly as it ships — the v86 engine, our
// SeaBIOS and the hard disk's zstd parts, through the same part-file buffer
// the browser uses — and saves the emulator's state at the desktop, so the
// page opens there in seconds instead of booting.
//
// It follows v86's own state builder (tools/docker/debian/
// build-state-raw-disk.js): the guest says it is ready on a serial port,
// the script waits for the screen to settle, then `save_state()`. The disk
// is async, so the state holds only the blocks written since boot and the
// parts the page downloads stay the installed image. Here it is the raw
// image (AsyncXHRBuffer, as v86's tool does in Node, where the part-file
// buffer's zstd Web Worker does not exist); in the page it is the zstd parts
// (AsyncXHRPartfileBuffer). Both share v86's `set`, BLOCK_SIZE and
// get_state/set_state (src/buffer.js), so the state is the same.
//
// The installed ReactOS signals on COM2: a script in its Startup folder
// (from the build's unattended setup) waits for the desktop to settle,
// deletes itself and writes RHC-DESKTOP. The script exits as soon as the
// state is written.
//
// Usage:
//   node scripts/reactos_state.mjs --game priv/static/arcade/reactos --disk tmp/reactos/disk.img \
//     --out state.bin.zst [--settle 15] [--timeout 600]
// The emulator's settings are the page's: both read the build's machine.json.

import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { createRequire } from "node:module";

function parseArgs(argv) {
  const opts = { settle: 15, timeout: 600 };
  for (let i = 2; i < argv.length; i += 2) {
    const [key, value] = [argv[i], argv[i + 1]];
    if (key === "--game") opts.game = value;
    else if (key === "--out") opts.out = value;
    else if (key === "--settle") opts.settle = Number(value);
    else if (key === "--timeout") opts.timeout = Number(value);
    else if (key === "--disk") opts.disk = value;
    else throw new Error(`unknown argument ${key}`);
  }
  if (!opts.game || !opts.disk || !opts.out) throw new Error("--game, --disk and --out are required");
  return opts;
}

const opts = parseArgs(process.argv);
const game = path.resolve(opts.game);
const { V86 } = createRequire(import.meta.url)(path.join(game, "libv86.js"));
const machine = JSON.parse(fs.readFileSync(path.join(game, "machine.json"), "utf8"));
const { disk } = machine;
const started = Date.now();
const log = (message) => console.log(`[${((Date.now() - started) / 1000).toFixed(0)}s] ${message}`);

const emulator = new V86({
  wasm_path: path.join(game, "v86.wasm"),
  bios: { url: path.join(game, "seabios.bin") },
  vga_bios: { url: path.join(game, "vgabios.bin") },
  hda: {
    url: path.resolve(opts.disk),
    size: disk.size,
    async: true,
    fixed_chunk_size: disk.chunk_size,
  },
  memory_size: machine.memory_mb * 1024 * 1024,
  vga_memory_size: machine.vga_memory_mb * 1024 * 1024,
  acpi: machine.acpi,
  uart1: machine.uart1,
  autostart: true,
  disable_speaker: true,
  screen_dummy: true,
});

let com2 = "";
let saving = false;

emulator.add_listener("serial1-output-byte", (byte) => {
  com2 += String.fromCharCode(byte);
  if (saving || !com2.includes("RHC-DESKTOP")) return;
  saving = true;
  log(`desktop ready; waiting ${opts.settle}s for the screen to settle`);
  setTimeout(save, opts.settle * 1000);
});

async function save() {
  const state = await emulator.save_state();
  const packed = zlib.zstdCompressSync(Buffer.from(state), {
    params: { [zlib.constants.ZSTD_c_compressionLevel]: 19 },
  });
  fs.writeFileSync(opts.out, packed);
  log(`state: ${state.byteLength} bytes, ${packed.length} packed, in ${opts.out}`);
  emulator.stop();
  process.exit(0);
}

setTimeout(() => {
  log(`no RHC-DESKTOP on COM2 within ${opts.timeout}s`);
  process.exit(1);
}, opts.timeout * 1000);
