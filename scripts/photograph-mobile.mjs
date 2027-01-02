#!/usr/bin/env node
// Installs the demo on the emulator or simulator that is on, goes through the tabs and photographs each screen, and then
// the icon, where the system shows it:
// node scripts/photograph-mobile.mjs android mobile/build/app/outputs/flutter-apk/app-demo-release.apk photos
// node scripts/photograph-mobile.mjs iphone mobile/build/ios/iphonesimulator/Runner.app photos
//
// On Android it finds each thing by its name, as TalkBack does, and touches it. It also buys a ticket, and kills the app
// twice on the way: the purchase has to go on from where it was. Then it gets in a line, says yes to what the system
// asks, and puts the phone away: the notice has to come with the app closed, and to open the seats. With those tickets
// bought, it goes to work at the gate and reads one of them, twice. In the end it takes the internet of the demo away
// and kills the app once more, and the tickets have to be there.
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
const TURN = "Chegou a sua vez: Noite do Rock";
const BANK = "Abrir o app do banco (simulado)";
/** At the bank of the demo, which is a page of its own. */
const pay = (amount) => [`Pagar R$\u{a0}${amount}`, "Voltar para o Esgotado"];
/** What a small phone only shows further down the page. */
const below = (name) => ({ name, isBelow: true });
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
  { name: "conta-dentro", touch: ["Entrar"], says: "Meus pedidos" },
  { name: "licencas", route: "/conta/licencas", touch: [below("Licenças")], says: "1 licença" },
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
  { name: "banco", touch: ["Pague o Pix", BANK], says: `Pagar ${HALF}` },
  { name: "pago", touch: pay("27,50"), says: "Ver ingressos" },
  { name: "pedidos", touch: ["Fechar", "Conta", "Meus pedidos"], says: "Confirmado" },
  { name: "carteira", touch: ["Ingressos"], says: "Guardados neste aparelho" },
  { name: "fila", touch: ["Eventos", "Noite do Rock", "Entrar na fila"], says: "pessoas na sua frente" },
  { name: "fila-aviso", touch: [below("Avise quando for a minha vez")], asks: true, says: "Aviso ligado" },
  { name: "barra-fila", touch: ["Voltar", "Voltar"], says: "Noite do Rock, na fila" },
  // The first touch goes back to the orders, and the second to the first screen of the tab
  { name: "aviso", touch: ["Conta", "Conta", below("Acelerar a fila")], rings: true, says: TURN },
  {
    name: "assentos-com-passe",
    // The others of the demo leave these two for a long while
    touch: [TURN, "Cadeira Superior", "Fileira B", "Fileira B, assento 3", "Fileira B, assento 4"],
    says: "Reservar 2 assentos",
    counts: true,
  },
  {
    name: "pago-da-fila",
    touch: ["Reservar 2 assentos", "Continuar o pagamento", "Fechar pedido", BANK, ...pay("264,00")],
    says: "Ver ingressos",
  },
  { name: "carteira-da-fila", touch: ["Ver ingressos"], says: "Arena Recife, Recife, 2 ingressos" },
  {
    name: "portaria",
    touch: ["Conta", below("Trabalhar na portaria"), below("Noite do Rock")],
    // adb does not type an accent
    types: "Portal B",
    says: "Portal B",
    isOnColor: false,
  },
  { name: "portaria-valido", touch: ["Começar a ler", "Inteira"], says: "Válido", isOnColor: true },
  // It is off for a while: the same ticket does not count again before that
  { name: "portaria-usado", touch: ["Inteira"], says: "pelo Portal B" },
  { name: "portaria-sem-resposta", touch: ["Sem resposta"], says: "Não deixe entrar ainda" },
  { name: "portaria-confira", touch: ["Sem resposta"], says: "Se é a mesma pessoa" },
  // The events again, and there is a photo of them
  { touch: ["Fechar", "Conta", below("Voltar a comprar")], says: "Noite do Rock" },
  { name: "conta-sem-internet", touch: ["Conta", below("Cortar a internet")], says: "Ligar a internet" },
  { name: "eventos-sem-internet", dies: true, touch: [], says: "Última lista" },
  {
    name: "ingresso-sem-internet",
    touch: ["Ver ingressos", below("Riso Solto")],
    says: "QR code do ingresso",
    isOnColor: true,
  },
];
const SERVICE = new URL("http://127.0.0.1:8181");
// Who draws each thing on Android, and what opens it
const THE_APP = { from: APP, open: `am start -n ${APP}/br.dev.erick.soldout.MainActivity` };
const THE_NOTICES = { from: "com.android.systemui", open: "cmd statusbar expand-notifications" };
const ITS_SETTINGS = {
  from: "com.android.settings",
  open: `am start -a android.settings.APPLICATION_DETAILS_SETTINGS -d package:${APP}`,
};
const COMPLAINT = /exception caught|unhandled exception|another exception|fatal exception|fatal signal|fatal error/i;

const sdk = process.env.ANDROID_HOME ?? (process.env.LOCALAPPDATA && join(process.env.LOCALAPPDATA, "Android", "Sdk"));
const simctl = (...args) => run("xcrun", ["simctl", ...args], 600);

const android = {
  patience: 180_000,
  /** One for each time that the app opened. */
  pids: [],

  async start(apk) {
    // On a slow machine a service of the emulator may stop, and Android would tell it in a window over the app
    adb("shell", "settings put global hide_error_dialogs 1");
    // With its screen off, the emulator of Android 7 lets the processor sleep, and does not hear adb again when it wakes
    // up. Only an emulator without the Play Store lets this be done, and the others have never needed it
    adb("shell", "su 0 sh -c 'echo photos > /sys/power/wake_lock' || true");
    // What another time left behind, like a place in a line, would change what comes up
    adb("shell", `pm uninstall ${APP} || true`);
    // The other way is faster, and on Android 7 it sometimes never ends
    adb("install", "--no-streaming", apk);
    // Right after turning on, the status bar is still to come, and it changes how much room the app has
    await until("a barra de status", () => `${adb("shell", "dumpsys window windows")}`.includes(" StatusBar}"));
    adb("logcat", "-c");
    await this.open();
  },

  async open() {
    openOnAndroid(THE_APP);
    this.pids.push(await until("o app", pidOnAndroid));
  },

  canGoTo: () => true,

  async goTo({ dies, touch, types, asks, rings, says, isOnColor }) {
    if (dies) {
      adb("shell", `am force-stop ${APP}`);
      await this.open();
    }
    for (const wanted of touch) {
      await this.touch(wanted);
    }
    if (types) {
      await this.type(types);
    }
    if (asks) {
      await this.sayYes();
    }
    if (rings) {
      await this.putAway(says);
    }
    await find(rings ? THE_NOTICES : THE_APP, withWords(says), says);
    if (isOnColor !== undefined && versionOfAndroid() >= 30) {
      await until(`os botões do sistema ${isOnColor ? "claros" : "escuros"}`, () => hasLightButtons() === isOnColor);
    }
    holdTheStatusBar();
  },

  async touch(wanted) {
    const { name, isBelow } = wanted.name ? wanted : { name: wanted };
    if (name === TURN) {
      return this.touchNotice();
    }
    const thing = await find(THE_APP, withName(name), name, isBelow);
    touchOnAndroid(thing);
    // The page that is leaving may have a thing with the same name as the next one
    for (let tries = 0; tries < 5 && readAndroid() === thing.page; tries++) {
      await sleep(500);
    }
  },

  /** In the only field of the page. Enter puts the keyboard away. */
  async type(words) {
    touchOnAndroid(await find(THE_APP, ({ isField }) => isField, "o campo", true));
    await sleep(1_000);
    adb("shell", `input text '${words.replaceAll(" ", "%s")}'; input keyevent ENTER`);
  },

  /**
   * It opens the app that was closed. Not from the lock screen: an old Android wants two touches there, and in a second.
   * Nor by the title: Android 7 takes that for a touch on the arrow over it, and only folds the notice.
   */
  async touchNotice() {
    openOnAndroid(THE_NOTICES);
    touchOnAndroid(await find(THE_NOTICES, withWords("Você tem até as "), "o texto do aviso"));
    this.pids.push(await until("o app", pidOnAndroid));
  },

  /** To all that the system asks before it lets an app notify at the right time. What it asks depends on its age. */
  async sayYes() {
    const version = versionOfAndroid();
    if (version >= 33) {
      const isYes = ({ id }) => id.endsWith(":id/permission_allow_button");
      const yes = await until("a permissão dos avisos", () => thingsOnAndroid().find(isYes));
      await keepPhoto("aviso-permissao", 3_000);
      touchOnAndroid(yes);
    }
    if (version >= 34) {
      const settings = await find(THE_APP, withName("Abrir os ajustes"), "Abrir os ajustes");
      await keepPhoto("aviso-alarmes", 3_000);
      touchOnAndroid(settings);
      const theSwitch = (isOn) => () =>
        thingsOnAndroid().find((it) => it.from === ITS_SETTINGS.from && it.isOn === isOn);
      touchOnAndroid(await until("a permissão dos alarmes", theSwitch(false)));
      await until("a permissão dos alarmes ligada", theSwitch(true));
      adb("shell", "input keyevent BACK");
    }
  },

  /** The screen is off and the app is closed when the notice comes. A forced stop would take the notice away too. */
  async putAway(notice) {
    adb("shell", "input keyevent HOME");
    await until("o app fechado", () => {
      // With no user in it, Android 7 does nothing, and says nothing
      adb("shell", `am kill --user 0 ${APP}`);
      return pidOnAndroid() === "";
    });
    adb("shell", "input keyevent SLEEP");
    await until("o aviso", () => `${adb("shell", "dumpsys notification --noredact")}`.includes(notice));
    adb("shell", "input keyevent WAKEUP");
  },

  /** The page of the app in the settings: every Android has one, with the icon and the name. */
  async showIcon() {
    await find(ITS_SETTINGS, withWords("Esgotado Demo"), "Esgotado Demo");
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
  if (!screen.name) {
    continue;
  }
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

/** Waits for a thing. The last one, if there are many: the tabs come after what is on the page. */
function find(place, isIt, what, isBelow = false) {
  let opened = 0;
  return until(what, () => {
    const things = thingsOnAndroid();
    const found = things.findLast(isIt);
    if (found) {
      return found;
    }
    const withId = (wanted) => things.find(({ id }) => id === `android:id/${wanted}`);
    // "System UI isn't responding" or "Bluetooth keeps stopping", from when the emulator was still turning on
    const answer = withId("aerr_wait") ?? withId("aerr_close");
    if (answer) {
      touchOnAndroid(answer);
    } else if (!things.some(({ from }) => from === place.from) && Date.now() - opened > 20_000) {
      openOnAndroid(place); // Something else is in front: the home screen and the lock may come later than the app
      opened = Date.now();
    } else if (isBelow) {
      scrollOnAndroid(things);
    }
    return undefined;
  });
}

/**
 * With the same time and icons, so that two photos only differ in what the app drew. Again on every screen, for the bar
 * does not hear this while it is starting, and forgets it if it starts over.
 */
function holdTheStatusBar() {
  const commands = [
    "enter",
    "clock -e hhmm 0941",
    "battery -e level 100 -e plugged false",
    "network -e wifi show -e level 4 -e fully true -e mobile hide",
    "notifications -e visible false",
  ].map((command) => `am broadcast -a com.android.systemui.demo -e command ${command}`);
  adb("shell", ["settings put global sysui_demo_allowed 1", ...commands].join("; "));
}

function versionOfAndroid() {
  return Number(adb("shell", "getprop ro.build.version.sdk"));
}

/**
 * What the system made of what the app asked: dark ones over paper, which it calls a light bar, and light ones over a
 * color. From Android 15 on it may keep them dark, and nothing inside the app would know. Before Android 11 it does not
 * tell. A photo is not enough: on some emulators it is the home screen that draws them, and it does not ask the app.
 */
function hasLightButtons() {
  const bars = `${adb("shell", "dumpsys window | grep mLastAppearance= || true")}`;
  return !bars.includes("LIGHT_NAVIGATION_BARS");
}

function withWords(words) {
  return ({ names }) => names.some((name) => name.includes(words));
}

/**
 * To be touched: a button that is off does not do, nor does a text that says the same. After its own name, a thing tells
 * what else is written on it. Before Android 9, an icon starts with a new line.
 */
function withName(wanted) {
  const isIt = (name) => name.startsWith(wanted) && /^($|[,.]|&#10;)/.test(name.slice(wanted.length));
  return ({ names, hears }) => hears && names.some((name) => isIt(name.replace(/^(&#10;)+/, "")));
}

function openOnAndroid({ open }) {
  adb("shell", `wm dismiss-keyguard; ${open}`);
}

/** Half a page. The last one that moves, for the page is over the ones that it covers. */
function scrollOnAndroid(things) {
  const page = things.findLast(({ moves }) => moves);
  if (page) {
    const [x, y] = page.middle;
    const quarter = Math.round(page.height / 4);
    adb("shell", `input swipe ${x} ${y + quarter} ${x} ${y - quarter} 500`);
  }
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
      height: bottom - top,
      moves: node.scrollable === "true",
      // Neither, when it is no switch
      isOn: node.checkable === "true" ? node.checked === "true" : undefined,
      hears: node.clickable === "true" && node.enabled === "true",
      isField: node.class === "android.widget.EditText",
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
