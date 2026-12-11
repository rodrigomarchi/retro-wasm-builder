#!/usr/bin/env node
// Measures the built DOS PC in Chromium, served by `make serve`, over a network
// shaped like a slow, far host (CDP: 200 KB/s down, 250 ms RTT): the static host
// in Helsinki seen from the Americas, before it moved to Sun; kept as the worst case.
// The numbers decide the plan's checks; nothing here is a regression test.
//
//   session  time to C:\> and through a short session (DIR /S of the games,
//            then NetHack until its title is on screen), on a first and a
//            second visit (the second only revalidates), with the bytes moved
//   idle     main-thread busy share over 30 s sitting at C:\>
//   jank     a parent page embeds the PC (?embed=1) the way the chat window
//            would; measures in the parent the lateness of a 16 ms timer and
//            the key-to-frame latency of a textarea, p95, with the PC at C:\>
//            and with Kraptor running
//
// Usage: node scripts/dos_measure.mjs <session|idle|jank> [--base http://localhost:4001/freedos/]
// Playwright comes from the app's e2e install (../retro_hex_chat/e2e).

import { createRequire } from "node:module";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(path.join(here, "../../retro_hex_chat/e2e/package.json"));
const { chromium } = require("playwright");

const scenario = process.argv[2];
const baseIndex = process.argv.indexOf("--base");
const base = baseIndex > 0 ? process.argv[baseIndex + 1] : "http://localhost:4001/freedos/";
const NETWORK = { offline: false, latency: 250, downloadThroughput: 200 * 1024, uploadThroughput: 200 * 1024 };

function p95(values) {
  const sorted = [...values].sort((a, b) => a - b);
  return sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * 0.95))];
}

async function shaped(page) {
  const cdp = await page.context().newCDPSession(page);
  await cdp.send("Network.enable");
  await cdp.send("Network.emulateNetworkConditions", NETWORK);
  await cdp.send("Performance.enable");
  let bytes = 0;
  cdp.on("Network.loadingFinished", (e) => { bytes += e.encodedDataLength; });
  return { cdp, bytes: () => bytes, reset: () => { bytes = 0; } };
}

// Wait for text anywhere on the DOS screen of `frame`.
async function screenHas(frame, text, timeoutMs) {
  try {
    await frame.waitForFunction(
      (t) => window.rhcDos && window.rhcDos.emulator.screen_adapter.get_text_screen().join("\n").includes(t),
      text,
      { timeout: timeoutMs, polling: 250 },
    );
  } catch (error) {
    const screen = await frame.evaluate(() => window.rhcDos.emulator.screen_adapter.get_text_screen().join("\n"));
    console.error(`--- waited for ${JSON.stringify(text)}; the screen shows ---\n${screen.trimEnd()}`);
    throw error;
  }
}

async function type(frame, text) {
  await frame.evaluate((t) => window.rhcDos.emulator.keyboard_send_text(t, 30), text);
}

// Type a command at the prompt, then wait for the prompt to come back: keys
// typed while DOS is busy overflow the BIOS's 15-key buffer and are lost.
async function command(frame, line) {
  await type(frame, line + "\n");
  await frame.waitForFunction(
    (typed) => {
      const rows = window.rhcDos.emulator.screen_adapter.get_text_screen().map((r) => r.trimEnd());
      const last = rows.filter((r) => r !== "").pop() || "";
      return /^[A-Z]:\\[^>]*>$/.test(last) && !last.endsWith(typed);
    },
    line,
    { timeout: 180000, polling: 250 },
  );
}

async function visit(page, net) {
  net.reset();
  const t0 = Date.now();
  await page.goto(base + "index.html?embed=1");
  await page.waitForFunction(() => window.rhcDos, null, { timeout: 120000 });
  await page.evaluate(() => window.rhcDos.ready);
  const ready = (Date.now() - t0) / 1000;
  await command(page, "DIR /S C:\\GAMES > NUL");
  await command(page, "CD \\GAMES\\NETHACK");
  await type(page, "NETHACK\n");
  await screenHas(page, "NetHack", 60000);
  const total = (Date.now() - t0) / 1000;
  return { ready_s: ready, session_s: total, kb: Math.round(net.bytes() / 1024) };
}

async function session(browser) {
  const context = await browser.newContext();
  const page = await context.newPage();
  const net = await shaped(page);
  const first = await visit(page, net);
  const second = await visit(page, net);
  return { first, second, sum_s: +(first.session_s + second.session_s).toFixed(1) };
}

async function idle(browser) {
  const page = await (await browser.newContext()).newPage();
  const { cdp } = await shaped(page);
  await page.goto(base + "index.html?embed=1");
  await page.waitForFunction(() => window.rhcDos, null, { timeout: 120000 });
  await page.evaluate(() => window.rhcDos.ready);
  await page.waitForTimeout(3000);
  const busy = async () => (await cdp.send("Performance.getMetrics")).metrics.find((m) => m.name === "TaskDuration").value;
  const before = await busy();
  await page.waitForTimeout(30000);
  return { busy_share: +((await busy()) - before) / 30 };
}

const PARENT = `<!DOCTYPE html><html><body style="margin:0">
<textarea id="t" style="width:600px;height:60px"></textarea>
<iframe id="f" src="index.html?embed=1" style="width:720px;height:400px" allow="autoplay; fullscreen"></iframe>
<script>
  window.lag = []; window.keys = [];
  let last = performance.now();
  setInterval(() => { const now = performance.now(); window.lag.push(Math.max(0, now - last - 16)); last = now; }, 16);
  document.getElementById("t").addEventListener("keydown", (e) => {
    const start = e.timeStamp;
    requestAnimationFrame(() => window.keys.push(performance.now() - start));
  });
</script></body></html>`;

async function probe(page, label) {
  await page.evaluate(() => { window.lag = []; window.keys = []; });
  await page.click("#t");
  for (let i = 0; i < 60; i++) {
    await page.keyboard.type("x");
    await page.waitForTimeout(400);
  }
  const { lag, keys } = await page.evaluate(() => ({ lag: window.lag, keys: window.keys }));
  return { label, timer_lag_p95_ms: +p95(lag).toFixed(1), key_latency_p95_ms: +p95(keys).toFixed(1) };
}

async function jank(browser) {
  const page = await (await browser.newContext()).newPage();
  const cdp = await page.context().newCDPSession(page);
  await cdp.send("Performance.enable");
  const busy = async () => (await cdp.send("Performance.getMetrics")).metrics.find((m) => m.name === "TaskDuration").value;
  await page.route(base + "parent.html", (route) => route.fulfill({ contentType: "text/html", body: PARENT }));
  await page.goto(base + "parent.html");
  const frame = page.frame({ url: /index\.html/ });
  await frame.waitForFunction(() => window.rhcDos, null, { timeout: 120000 });
  await frame.evaluate(() => window.rhcDos.ready);
  let b0 = await busy();
  const atPrompt = { ...(await probe(page, "prompt")), busy_share: +(((await busy()) - b0) / 24).toFixed(2) };
  await command(frame, "CD \\GAMES\\KRAPTOR");
  await type(frame, "KRAPTOR\n");
  await page.waitForTimeout(20000);
  b0 = await busy();
  const inGame = { ...(await probe(page, "kraptor")), busy_share: +(((await busy()) - b0) / 24).toFixed(2) };
  return { atPrompt, inGame };
}

const browser = await chromium.launch({ headless: true, args: ["--autoplay-policy=no-user-gesture-required"] });
try {
  const run = { session, idle, jank }[scenario];
  if (!run) throw new Error("scenario: session | idle | jank");
  console.log(JSON.stringify({ scenario, ...(await run(browser)) }, null, 2));
} finally {
  await browser.close();
}
