#!/usr/bin/env node
// Runs the journeys of the app from inside it, on the iPhone simulator that is on, and keeps the pictures they take:
// node scripts/run-mobile-journeys.mjs photos
//
// The app draws its own pictures and sends them here. What belongs to the system, as the window of the login, it does
// not see: it asks for one of the whole screen, and waits for it. A picture takes seconds, or minutes when the Mac is
// busy, and what has to be in it would be gone. It ends as the test did.

import { execFile, spawn } from "node:child_process";
import { mkdirSync } from "node:fs";
import { writeFile } from "node:fs/promises";
import { createServer } from "node:http";
import { join, resolve } from "node:path";
import { promisify } from "node:util";

const [folder] = process.argv.slice(2);
if (!folder) {
  console.error("uso: node scripts/run-mobile-journeys.mjs <pasta das fotos>");
  process.exit(1);
}
mkdirSync(folder, { recursive: true });

const { devices } = JSON.parse(await simctl("list", "devices", "booted", "--json"));
const [phone] = Object.values(devices).flat();
if (!phone) {
  console.error("nenhum iPhone ligado");
  process.exit(1);
}

const photographer = createServer(async (request, response) => {
  const file = join(folder, `${/^\/([a-z-]+)$/.exec(request.url)[1]}.png`);
  try {
    const picture = Buffer.concat(await request.toArray());
    if (picture.length > 0) {
      await writeFile(file, picture);
    } else {
      await simctl("io", phone.udid, "screenshot", "--type=png", file);
    }
    console.log(file);
  } catch (error) {
    console.error(`${file}: ${error.message}`);
    response.statusCode = 500;
  }
  response.end();
});
await new Promise((ready) => photographer.listen(0, "127.0.0.1", ready));

const test = spawn(
  "flutter",
  [
    "test",
    "integration_test/journeys_test.dart",
    ...["--flavor", "demo", "-d", phone.udid],
    // On GitHub the output would only come at the end
    ...["--reporter", "expanded"],
    // The simulator has the network of the Mac
    `--dart-define=PHOTOGRAPHER=http://127.0.0.1:${photographer.address().port}`,
  ],
  { cwd: resolve(import.meta.dirname, "..", "mobile"), stdio: "inherit" },
);
process.exit(await new Promise((done) => test.on("close", done)));

async function simctl(...args) {
  const { stdout } = await promisify(execFile)("xcrun", ["simctl", ...args], { timeout: 600_000 });
  return stdout;
}
