#!/usr/bin/env node
// Installs the demo on the emulator or simulator that is on, goes through the tabs and photographs each screen, and then
// the icon, where the system shows it:
// node scripts/photograph-mobile.mjs android mobile/build/app/outputs/flutter-apk/app-demo-release.apk photos
// node scripts/photograph-mobile.mjs iphone mobile/build/ios/iphonesimulator/Runner.app photos
//
// On Android it finds each thing by its name, as TalkBack does, and touches it. Nothing outside the simulator can touch
// an iPhone, so there the app opens again at each address.
//
// It ends in error if a screen does not come up, if two of them look the same, if the app closes by itself or if it
// complains in the log.

import { execFileSync } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";

const APP = "br.dev.erick.soldout.demo";
const SCREENS = [
  { name: "eventos", route: "/eventos", says: "Nenhum evento à venda" },
  { name: "ingressos", route: "/ingressos", touch: "Ingressos", says: "Você ainda não tem ingressos" },
  { name: "conta", route: "/conta", touch: "Conta", says: "Isto é uma demonstração" },
  { name: "licencas", route: "/conta/licencas", touch: "Licenças", says: "Powered by Flutter" },
];
const COMPLAINT = /exception caught|unhandled exception|another exception|fatal exception|fatal signal|fatal error/i;

const sdk = process.env.ANDROID_HOME ?? (process.env.LOCALAPPDATA && join(process.env.LOCALAPPDATA, "Android", "Sdk"));
const adb = (...args) => run(sdk ? join(sdk, "platform-tools", "adb") : "adb", args);
const simctl = (...args) => run("xcrun", ["simctl", ...args]);

const android = {
  async start(apk) {
    adb("install", "-r", apk);
    // The status bar stands still, so that two photos only differ in what the app drew
    adb("shell", "settings put global sysui_demo_allowed 1");
    for (const command of [
      "enter",
      "clock -e hhmm 2100",
      "battery -e level 100 -e plugged false",
      "network -e wifi show -e level 4 -e fully true -e mobile hide",
      "notifications -e visible false",
    ]) {
      adb("shell", `am broadcast -a com.android.systemui.demo -e command ${command}`);
    }
    adb("logcat", "-c");
    adb("shell", `am start -W -n ${APP}/br.dev.erick.soldout.MainActivity`);
  },

  async goTo({ touch, says }) {
    if (touch) {
      const [x, y] = await whereIs(touch, (name) => name === touch || name.startsWith(`${touch}&#10;`));
      adb("shell", `input tap ${x} ${y}`);
    }
    await whereIs(says, (name) => name.includes(says));
    await sleep(1_000); // The new screen may still be sliding in
  },

  /** The page of the app in the settings: every Android has one, with the icon and the name. */
  showIcon() {
    adb("shell", `am start -W -a android.settings.APPLICATION_DETAILS_SETTINGS -d package:${APP}`);
  },

  photo: () => adb("exec-out", "screencap", "-p"),
  isOpen: () => `${adb("shell", `pidof ${APP} || true`)}`.trim() !== "",
  log: () => `${adb("logcat", "-d", "-s", "flutter:V", "AndroidRuntime:E", "DEBUG:F", "libc:F")}`,
};

const iphone = {
  async start(app) {
    simctl("install", "booted", app);
    simctl("status_bar", "booted", "override", "--time", "21:00", "--batteryState", "charged", "--batteryLevel", "100");
    // The first opening of all is a slow one, and there is no asking the simulator what is on the screen
    await this.goTo(SCREENS[0]);
  },

  async goTo({ route }) {
    simctl("launch", "--terminate-running-process", "booted", APP, `--route=${route}`);
    await sleep(8_000);
  },

  /** The home screen. */
  showIcon() {
    simctl("terminate", "booted", APP);
  },

  photo: () => simctl("io", "booted", "screenshot", "--type=png", "-"),
  /** What is running has a number at the start of its line. */
  isOpen: () =>
    `${simctl("spawn", "booted", "launchctl", "list")}`.split("\n").some((line) => /^\d/.test(line) && line.includes(APP)),
  log: () => `${simctl("spawn", "booted", "log", "show", "--last", "5m", "--predicate", 'process == "Runner"')}`,
};

const [system, app, folder] = process.argv.slice(2);
const phone = { android, iphone }[system];
if (!phone || !app || !folder) {
  fail("uso: node scripts/photograph-mobile.mjs android|iphone <app> <pasta das fotos>");
}
mkdirSync(folder, { recursive: true });

await phone.start(app);
const photos = new Map();
for (const screen of SCREENS) {
  await phone.goTo(screen);
  const photo = keepPhoto(screen.name);
  for (const [name, other] of photos) {
    if (other.equals(photo)) {
      fail(`${screen.name} saiu igual a ${name}: a tela não abriu\n${phone.log()}`);
    }
  }
  photos.set(screen.name, photo);
}

const log = phone.log();
const complaints = log.split("\n").filter((line) => COMPLAINT.test(line));
if (complaints.length > 0) {
  fail(`o app reclamou:\n${log}`);
}
if (!phone.isOpen()) {
  fail(`o app fechou sozinho:\n${log}`);
}
phone.showIcon();
await sleep(3_000);
keepPhoto("icone");

function keepPhoto(name) {
  const photo = phone.photo();
  const file = join(folder, `${name}.png`);
  writeFileSync(file, photo);
  console.log(file);
  return photo;
}

/** The middle of the thing with that name; the last one, since the tabs come after what is on the page. */
async function whereIs(what, matches) {
  const screen = "/data/local/tmp/screen.xml";
  for (let attempt = 0; attempt < 30; attempt++) {
    const xml = `${adb("exec-out", `uiautomator dump ${screen} > /dev/null 2>&1 && cat ${screen} || true`)}`;
    const node = [...xml.matchAll(/<node [^>]*>/g)]
      .map(([tag]) =>
        Object.fromEntries([...tag.matchAll(/([a-z-]+)="([^"]*)"/g)].map(([, key, value]) => [key, value])),
      )
      // Before Android 9 the name goes as the text
      .findLast((one) => [one["content-desc"], one.text].some((name) => name && matches(name)));
    if (node) {
      const [left, top, right, bottom] = node.bounds.match(/\d+/g).map(Number);
      return [Math.round((left + right) / 2), Math.round((top + bottom) / 2)];
    }
    await sleep(1_000);
  }
  return fail(`"${what}" não apareceu na tela:\n${phone.log()}`);
}

function run(command, args) {
  return execFileSync(command, args, { maxBuffer: 64 * 1024 * 1024, stdio: ["ignore", "pipe", "inherit"] });
}

function fail(message) {
  console.error(message);
  process.exit(1);
}
