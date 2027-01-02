#!/usr/bin/env node
// Measures how long the app takes from the touch on its icon to the events on the screen (RNFM07), on the Android that is
// on the cable, or on an emulator, with the stack of this computer on. From the root:
// cd mobile; fvm flutter build apk --release --flavor soldout -t tool/measure_start.dart; cd ..
// node scripts/measure-mobile-start.mjs mobile/build/app/outputs/flutter-apk/app-soldout-release.apk
//
// It opens the app 10 times as on the first day, with nothing kept, and 10 times as on the others, with the list of the
// last time. It is always a cold start: the app is closed before. The clock starts when Android hears that it has to open
// the app, which is what the icon does, and stops when the frame with the events is ready for the screen.

import { execFileSync } from "node:child_process";
import { join } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";

const APP = "br.dev.erick.soldout";
const PORT = "tcp:8040";
const TIMES = 10;
const PATIENCE = 60_000;

const [apk] = process.argv.slice(2);
if (!apk) {
  console.error("uso: node scripts/measure-mobile-start.mjs <apk feito com tool/measure_start.dart>");
  process.exit(1);
}
const sdk = process.env.ANDROID_HOME ?? (process.env.LOCALAPPDATA && join(process.env.LOCALAPPDATA, "Android", "Sdk"));

adb("install", "-r", "--no-streaming", apk);
// To the app, this computer is the phone itself
adb("reverse", PORT, PORT);
console.log(`${shell("getprop ro.product.model")}, Android ${shell("getprop ro.build.version.release")}`);

for (const [name, prepare] of [
  ["Na primeira vez", `pm clear ${APP}`],
  ["Nas outras", `am force-stop ${APP}`],
]) {
  const starts = [];
  for (let time = 0; time < TIMES; time++) {
    shell(prepare);
    await sleep(2_000);
    starts.push(await start());
  }
  for (const [what, key] of [
    ["primeiro quadro", "first"],
    ["eventos na tela", "events"],
  ]) {
    const inOrder = starts.map((it) => it[key]).toSorted((a, b) => a - b);
    const middle = inOrder[Math.floor((inOrder.length - 1) / 2)];
    console.log(`${name}, ${what}: metade em até ${seconds(middle)}, a pior em ${seconds(inOrder.at(-1))}`);
  }
}
shell(`am force-stop ${APP}`);

async function start() {
  adb("logcat", "-c");
  shell(`am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n ${APP}/${APP}.MainActivity`);
  const limit = Date.now() + PATIENCE;
  while (Date.now() < limit) {
    const log = `${adb("logcat", "-d", "-v", "epoch", "-s", "ActivityTaskManager:I", "ActivityManager:I", "flutter:I")}`;
    const asked = new RegExp(`^ *([0-9.]+) .*START u0 .*cmp=${APP}/`, "m").exec(log);
    const ready = /RNFM07(.*): first frame (\d+), events (\d+)/.exec(log);
    if (asked && ready) {
      const [, mode, first, events] = ready;
      if (mode) {
        throw new Error("o APK não está em modo release");
      }
      const start = asked[1] * 1_000;
      return { first: first - start, events: events - start };
    }
    await sleep(500);
  }
  throw new Error("os eventos não apareceram: a stack está no ar?");
}

function seconds(time) {
  return `${(time / 1_000).toFixed(2).replace(".", ",")} s`;
}

function shell(command) {
  return `${adb("shell", command)}`.trim();
}

function adb(...args) {
  return execFileSync(sdk ? join(sdk, "platform-tools", "adb") : "adb", args, { maxBuffer: 2 ** 26, timeout: 300_000 });
}
