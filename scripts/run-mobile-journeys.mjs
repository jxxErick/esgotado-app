#!/usr/bin/env node
// Runs the journeys of the app from inside it, on the iPhone simulator that is on, and photographs it whenever one of
// them asks for it:
// node scripts/run-mobile-journeys.mjs photos
//
// The photos are of the whole screen, and not only of the app: the page of the login belongs to the system. It ends as
// the test did.

import { execFileSync, spawn } from "node:child_process";
import { mkdirSync } from "node:fs";
import { join, resolve } from "node:path";
import { createInterface } from "node:readline";

const [folder] = process.argv.slice(2);
if (!folder) {
  console.error("uso: node scripts/run-mobile-journeys.mjs <pasta das fotos>");
  process.exit(1);
}
mkdirSync(folder, { recursive: true });

const { devices } = JSON.parse(simctl("list", "devices", "booted", "--json"));
const [phone] = Object.values(devices).flat();
if (!phone) {
  console.error("nenhum iPhone ligado");
  process.exit(1);
}

const test = spawn(
  "flutter",
  // On GitHub the output would only come at the end, too late for the photos
  ["test", "integration_test/journeys_test.dart", "--flavor", "demo", "-d", phone.udid, "--reporter", "expanded"],
  { cwd: resolve(import.meta.dirname, "..", "mobile"), stdio: ["ignore", "pipe", "inherit"] },
);
const end = new Promise((done) => test.on("close", done));
for await (const line of createInterface({ input: test.stdout })) {
  console.log(line);
  const name = /photo: ([a-z-]+)/.exec(line)?.[1];
  if (name) {
    simctl("io", phone.udid, "screenshot", "--type=png", join(folder, `${name}.png`));
  }
}
process.exit(await end);

function simctl(...args) {
  return execFileSync("xcrun", ["simctl", ...args], { stdio: ["ignore", "pipe", "pipe"], timeout: 600_000 });
}
