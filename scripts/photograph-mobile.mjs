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
// complains in the log. What was on the screen when it gave up stays in erro.png.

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
    // On a slow machine a service of the emulator may stop, and Android would tell it in a window over the app
    adb("shell", "settings put global hide_error_dialogs 1");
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
    this.pid = pidOnAndroid();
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
  /** The same one from the start, and not another that Android opened in its place. */
  isOpen() {
    return this.pid !== "" && this.pid === pidOnAndroid();
  },
  /** With whatever else broke in the phone, for it may explain what happened to the app. */
  log: () => `${adb("logcat", "-d", "-s", "flutter:V", "AndroidRuntime:E", "DEBUG:F", "libc:F")}`,
  isFromApp(line) {
    return line.split(/ +/)[2] === this.pid;
  },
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
    await sleep(15_000);
  },

  /** The home screen. */
  showIcon() {
    simctl("terminate", "booted", APP);
  },

  photo: () => simctl("io", "booted", "screenshot", "--type=png", "-"),
  /** What is running has a number at the start of its line. */
  isOpen: () =>
    `${simctl("spawn", "booted", "launchctl", "list")}`
      .split("\n")
      .some((line) => /^\d/.test(line) && line.includes(APP)),
  log: () => `${simctl("spawn", "booted", "log", "show", "--last", "5m", "--predicate", 'process == "Runner"')}`,
  isFromApp: () => true,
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
const complaints = log.split("\n").filter((line) => COMPLAINT.test(line) && phone.isFromApp(line));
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
  let things = [];
  for (let attempt = 0; attempt < 30; attempt++) {
    things = thingsOnTheScreen();
    const thing = things.findLast(({ names }) => names.some(matches));
    if (thing) {
      return thing.middle;
    }
    // "System UI isn't responding", from when the emulator was still turning on: wait, as a person would
    const wait = things.find(({ id }) => id === "android:id/aerr_wait");
    if (wait) {
      adb("shell", `input tap ${wait.middle.join(" ")}`);
    }
    await sleep(1_000);
  }
  keepPhoto("erro");
  const names = things.flatMap((thing) => thing.names).join(" | ");
  return fail(`"${what}" não apareceu na tela, que mostrava: ${names || "nada"}\n${phone.log()}`);
}

function thingsOnTheScreen() {
  const file = "/data/local/tmp/screen.xml";
  const xml = `${adb("exec-out", `rm -f ${file}; uiautomator dump ${file} > /dev/null 2>&1; cat ${file} || true`)}`;
  return [...xml.matchAll(/<node [^>]*>/g)].map(([tag]) => {
    const node = Object.fromEntries([...tag.matchAll(/([a-z-]+)="([^"]*)"/g)].map(([, key, value]) => [key, value]));
    const [left, top, right, bottom] = node.bounds.match(/\d+/g).map(Number);
    return {
      id: node["resource-id"],
      // Before Android 9 the name goes as the text
      names: [node["content-desc"], node.text].filter(Boolean),
      middle: [Math.round((left + right) / 2), Math.round((top + bottom) / 2)],
    };
  });
}

function pidOnAndroid() {
  return `${adb("shell", `pidof ${APP} || true`)}`.trim();
}

function run(command, args) {
  return execFileSync(command, args, { maxBuffer: 64 * 1024 * 1024, stdio: ["ignore", "pipe", "inherit"] });
}

function fail(message) {
  console.error(message);
  process.exit(1);
}
