#!/usr/bin/env node
// Installs the demo on the emulator or simulator that is on, goes through the tabs and photographs each screen, and then
// the icon, where the system shows it:
// node scripts/photograph-mobile.mjs android mobile/build/app/outputs/flutter-apk/app-demo-release.apk photos
// node scripts/photograph-mobile.mjs iphone mobile/build/ios/iphonesimulator/Runner.app photos
//
// On Android it finds each thing by its name, as TalkBack does, and touches it. It also buys a ticket, and kills the app
// twice on the way: the purchase has to go on from where it was. In the end it opens the app in airplane mode, and the
// tickets have to be there.
//
// Nothing outside the simulator can touch an iPhone, so there the app opens again at each address, and the debug build
// tells what a screen reader would say. The purchase is with run-mobile-journeys.mjs, from inside the app.
//
// It ends in error if a screen does not come up, if it comes up blank, if two of them look the same, if the app closes by
// itself or if it complains in the log. What was on the screen when it gave up waiting stays in erro.png.

import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";

const APP = "br.dev.erick.soldout.demo";
const ROCK = "/eventos/de300000-0000-4000-8000-000000000001";
const LOWER_STALLS = "de300000-0000-4000-8002-000000000001";
const HALF = "R$\u{a0}27,50";
const SCREENS = [
  { name: "eventos", route: "/eventos", touch: [], says: "Noite do Rock" },
  { name: "evento", route: ROCK, touch: ["Noite do Rock"], says: "livres" },
  {
    name: "assentos",
    route: `${ROCK}/assentos?setor=${LOWER_STALLS}`,
    // On a small phone only the first sector is in sight, so the map opens there
    touch: ["Camarote", "Cadeira Inferior"],
    says: "Ao vivo",
  },
  // The address does not tell the map from the list
  { name: "assentos-lista", touch: ["Ver em lista"], says: "Fileira A" },
  {
    name: "ingressos",
    route: "/ingressos",
    touch: ["Voltar", "Voltar", "Ingressos"],
    says: "Entre para ver seus ingressos",
  },
  { name: "conta", route: "/conta", touch: ["Conta"], says: "Isto é uma demonstração" },
  // Who is in is no address to open: only a touch gets here
  { name: "conta-dentro", touch: ["Entrar"], says: "Sair deste aparelho" },
  { name: "licencas", route: "/conta/licencas", touch: ["Licenças"], says: "1 licença" },
  {
    name: "pagamento",
    // The app remembers that the list was better than the map. In the demo, the others always buy the same seats, and
    // never this one
    touch: [
      ...["Eventos", "Show", "Forró do Sertão", "Escolher assentos", "Mezanino", "Fileira A, assento 2"],
      ...["Reservar 1 assento", "Continuar o pagamento", "Meia"],
    ],
    says: HALF,
    counts: true,
  },
  { name: "barra-reserva", dies: true, touch: [], says: "1 assento guardado", counts: true },
  // Still the half ticket that was chosen before
  { name: "pagamento-de-volta", touch: ["1 assento guardado"], says: HALF, counts: true },
  { name: "pix", touch: ["Fechar pedido"], says: "Copiar código Pix", counts: true },
  { name: "barra-pix", dies: true, touch: [], says: "Pague o Pix", counts: true },
  // The bank of the demo pays by itself, half a minute after the app opens
  { name: "pago", touch: ["Pague o Pix"], says: "Ver ingressos" },
  { name: "pedidos", touch: ["Fechar", "Conta", "Meus pedidos"], says: "Confirmado" },
  { name: "carteira", touch: ["Ingressos"], says: "Guardados neste aparelho" },
  { name: "eventos-sem-internet", flies: true, dies: true, touch: [], says: "Última lista" },
  { name: "ingresso-sem-internet", flies: true, touch: ["Ver ingressos", "Riso Solto"], says: "QR code do ingresso" },
];
const SERVICE = new URL("http://127.0.0.1:8181");
// Who draws each thing on Android, and what opens it
const THE_APP = { from: APP, open: `-n ${APP}/br.dev.erick.soldout.MainActivity` };
const ITS_SETTINGS = {
  from: "com.android.settings",
  open: `-a android.settings.APPLICATION_DETAILS_SETTINGS -d package:${APP}`,
};
const COMPLAINT = /exception caught|unhandled exception|another exception|fatal exception|fatal signal|fatal error/i;

const sdk = process.env.ANDROID_HOME ?? (process.env.LOCALAPPDATA && join(process.env.LOCALAPPDATA, "Android", "Sdk"));
const simctl = (...args) => run("xcrun", ["simctl", ...args], 600);

const android = {
  patience: 180_000,
  /** One for each time that the app opened. */
  pids: [],

  async start(apk) {
    this.version = Number(adb("shell", "getprop ro.build.version.sdk"));
    adb("install", "-r", apk);
    // On a slow machine a service of the emulator may stop, and Android would tell it in a window over the app
    adb("shell", "settings put global hide_error_dialogs 1");
    // Right after turning on, the status bar is still to come, and it changes how much room the app has
    await until("a barra de status", () => `${adb("shell", "dumpsys window windows")}`.includes(" StatusBar}"));
    adb("logcat", "-c");
    await this.open();
  },

  async open() {
    openOnAndroid(THE_APP);
    this.pids.push(await until("o app", pidOnAndroid));
  },

  /** Before Android 11 there is no command for the airplane mode. */
  canGoTo({ flies }) {
    return !flies || this.version >= 30;
  },

  async goTo({ flies = false, dies, touch, says }) {
    if (flies) {
      this.takeOff();
    }
    if (dies) {
      adb("shell", `am force-stop ${APP}`);
      await this.open();
    }
    for (const wanted of touch) {
      const thing = await find(THE_APP, (name) => isCalled(name, wanted), wanted);
      touchOnAndroid(thing);
      // The page that is leaving may have a thing with the same name as the next one
      for (let tries = 0; tries < 5 && readAndroid() === thing.page; tries++) {
        await sleep(500);
      }
    }
    await find(THE_APP, (name) => name.includes(says), says);
    holdTheStatusBar(flies);
  },

  /** However this ends, the phone has its network back. */
  takeOff() {
    if (!this.isFlying) {
      this.isFlying = true;
      process.once("exit", () => adb("shell", "cmd connectivity airplane-mode disable"));
      adb("shell", "cmd connectivity airplane-mode enable");
    }
  },

  /** The page of the app in the settings: every Android has one, with the icon and the name. */
  async showIcon() {
    await find(ITS_SETTINGS, (name) => name === "Esgotado Demo", "Esgotado Demo");
  },

  names: () => thingsOnAndroid().flatMap(({ names }) => names),
  photo: () => adb("exec-out", "screencap", "-p"),
  /** The same one that was opened, and not another that Android put in its place. */
  isOpen() {
    return this.pids.at(-1) === pidOnAndroid();
  },
  /** With whatever else broke in the phone, for it may explain what happened to the app. */
  log: () => `${adb("logcat", "-d", "-s", "flutter:V", "AndroidRuntime:E", "DEBUG:F", "libc:F")}`,
  isFromApp(line) {
    return this.pids.includes(line.split(/ +/)[2]);
  },
};

const iphone = {
  /** The Mac of the CI is slow: the first opening of all has taken six minutes. */
  patience: 600_000,

  async start(app) {
    simctl("install", "booted", app);
    // The time has to fit a clock of 12 hours
    simctl("status_bar", "booted", "override", "--time", "9:41", "--batteryState", "charged", "--batteryLevel", "100");
  },

  canGoTo: ({ route }) => route !== undefined,

  async goTo({ route, says }) {
    const service = [`--vm-service-port=${SERVICE.port}`, "--disable-service-auth-codes"];
    simctl("launch", "--terminate-running-process", "booted", APP, `--route=${route}`, ...service);
    await until(says, async () => (await this.names()).some((name) => name.includes(says)));
  },

  /** The home screen. */
  async showIcon() {
    simctl("terminate", "booted", APP);
  },

  /** Through the port that a debug build opens to the tools of Dart. None until the first frame is on the screen. */
  async names() {
    const ask = async (question) => {
      const answer = await fetch(new URL(question, SERVICE), { signal: AbortSignal.timeout(10_000) });
      return (await answer.json()).result;
    };
    try {
      const [{ id }] = (await ask("getVM")).isolates;
      const { enabled } = await ask(`ext.flutter.didSendFirstFrameRasterizedEvent?isolateId=${id}`);
      if (enabled !== "true") {
        return [];
      }
      const { data } = await ask(`ext.flutter.debugDumpSemanticsTreeInTraversalOrder?isolateId=${id}`);
      // Each name comes broken into lines, between the branches of a tree
      return [...data.replace(/[\s│├└─]+/g, " ").matchAll(/label: "([^"]*)"/g)].map(([, name]) => name);
    } catch {
      return []; // Still opening
    }
  },
  /** By way of a file: to simctl "-" is the name of one, and not the output. */
  photo() {
    const file = join(tmpdir(), "iphone.png");
    simctl("io", "booted", "screenshot", "--type=png", file);
    return readFileSync(file);
  },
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
console.log("instalado");
const photos = new Map();
for (const screen of SCREENS.filter((screen) => phone.canGoTo(screen))) {
  await phone.goTo(screen);
  const photo = await keepPhoto(screen.name, screen.counts ? 3_000 : 60_000);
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
await phone.showIcon();
await keepPhoto("icone", 60_000);

/**
 * Once the screen stops changing: the text is there before the drawing. What never stops, as the time that is left to
 * pay, is photographed as it is after the wait.
 */
async function keepPhoto(name, wait) {
  const end = Date.now() + wait;
  let before;
  let photo;
  do {
    before = photo;
    await sleep(1_000);
    photo = phone.photo();
  } while ((isBlank(photo) || !before?.equals(photo)) && Date.now() < end);
  save(name, photo);
  if (isBlank(photo)) {
    fail(`${name} saiu em branco\n${phone.log()}`);
  }
  return photo;
}

/** One color alone shrinks to almost nothing: more than 100 pixels in each byte, and the screens of the app have 40. */
function isBlank(png) {
  const [width, height] = [png.readUInt32BE(16), png.readUInt32BE(20)];
  return width * height > 100 * png.length;
}

function save(name, photo) {
  const file = join(folder, `${name}.png`);
  writeFileSync(file, photo);
  console.log(file);
}

/** Looks for it until it is there, but not forever. */
async function until(what, look) {
  for (const end = Date.now() + phone.patience; Date.now() < end; await sleep(1_000)) {
    const found = await look();
    if (found) {
      return found;
    }
  }
  save("erro", phone.photo());
  const names = (await phone.names()).join(" | ");
  return fail(`"${what}" não apareceu, e a tela mostrava: ${names || "nada"}\n${phone.log()}`);
}

/** Waits for a thing by its name. The last one, if there are many: the tabs come after what is on the page. */
function find(place, isIt, what) {
  let opened = 0;
  return until(what, () => {
    const things = thingsOnAndroid();
    const wait = things.find(({ id }) => id === "android:id/aerr_wait");
    if (wait) {
      touchOnAndroid(wait); // "System UI isn't responding", from when the emulator was still turning on
    } else if (!things.some(({ from }) => from === place.from) && Date.now() - opened > 20_000) {
      openOnAndroid(place); // Something else is in front: the home screen and the lock may come later than the app
      opened = Date.now();
    }
    return things.findLast(({ names }) => names.some(isIt));
  });
}

/**
 * With the same time and icons, so that two photos only differ in what the app drew. Again on every screen, for the bar
 * does not hear this while it is starting, and forgets it if it starts over.
 */
function holdTheStatusBar(flies) {
  const commands = [
    "enter",
    "clock -e hhmm 0941",
    "battery -e level 100 -e plugged false",
    flies
      ? "network -e airplane show -e wifi hide -e mobile hide"
      : "network -e airplane hide -e wifi show -e level 4 -e fully true -e mobile hide",
    "notifications -e visible false",
  ].map((command) => `am broadcast -a com.android.systemui.demo -e command ${command}`);
  adb("shell", ["settings put global sysui_demo_allowed 1", ...commands].join("; "));
}

/** After its own name, a thing tells what else is written on it. Before Android 9, an icon starts with a new line. */
function isCalled(name, wanted) {
  const said = name.replace(/^(&#10;)+/, "");
  return said.startsWith(wanted) && /^($|[,.]|&#10;)/.test(said.slice(wanted.length));
}

function openOnAndroid({ open }) {
  adb("shell", `wm dismiss-keyguard; am start ${open}`);
}

function touchOnAndroid({ middle }) {
  adb("shell", `input tap ${middle.join(" ")}`);
}

/** All that is on the screen, as it is told to whoever cannot see it. */
function readAndroid() {
  const file = "/data/local/tmp/screen.xml";
  return `${adb("exec-out", `rm -f ${file}; uiautomator dump ${file} > /dev/null 2>&1; cat ${file} || true`)}`;
}

function thingsOnAndroid() {
  const page = readAndroid();
  return [...page.matchAll(/<node [^>]*>/g)].map(([tag]) => {
    const node = Object.fromEntries([...tag.matchAll(/([a-z-]+)="([^"]*)"/g)].map(([, key, value]) => [key, value]));
    const [left, top, right, bottom] = node.bounds.match(/\d+/g).map(Number);
    return {
      page,
      id: node["resource-id"],
      from: node.package,
      // Before Android 9 the name goes as the text
      names: [node["content-desc"], node.text].filter(Boolean),
      middle: [Math.round((left + right) / 2), Math.round((top + bottom) / 2)],
    };
  });
}

function pidOnAndroid() {
  return `${adb("shell", `pidof ${APP} || true`)}`.trim();
}

function adb(...args) {
  const program = sdk ? join(sdk, "platform-tools", "adb") : "adb";
  try {
    return run(program, args, 120);
  } catch (error) {
    if (error.code !== "ETIMEDOUT") {
      throw error;
    }
    // Now and then an emulator lets a command go without an answer
    console.error(`sem resposta em 2 min, tentando outra vez: adb ${args.join(" ")}`);
    return run(program, args, 120);
  }
}

/** What the command complains about only shows up if it fails, in the error. */
function run(command, args, seconds) {
  return execFileSync(command, args, {
    maxBuffer: 64 * 1024 * 1024,
    stdio: ["ignore", "pipe", "pipe"],
    timeout: seconds * 1_000,
  });
}

function fail(message) {
  console.error(message);
  process.exit(1);
}
