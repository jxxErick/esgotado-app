#!/usr/bin/env node
// Records what the API answers, for the contract test of the phone app (docs/mobile/04-code-standards.md, 6):
// node scripts/record-mobile-fixtures.mjs
//
// It publishes a few events in João Pessoa (only the ones that are not there yet), asks the gateway what the app asks and
// saves each answer in mobile/test/fixtures/. To have something to hear from the live seats, it holds a seat and lets it
// go. To hear from the login, it signs in as the demo customer, and out; in the meantime it holds seats and hears every no
// that there is, one of them for a seat that it bought the first time. Ids and tokens are numbered as they appear, so
// recording again changes only what the API changed, and no token is saved.
//
// It reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { readdirSync, rmSync, writeFileSync } from "node:fs";
import { APP_CLIENT, LOGIN_PATH, RETURN_ADDRESS, signIn } from "./lib/app-login.mjs";
import {
  BASE,
  REAL_MAIL,
  ROOT,
  buyTickets,
  call,
  expect,
  freeSeats,
  login,
  publishEvent,
  waitFor,
} from "./lib/stack.mjs";

const FIXTURES = `${ROOT}mobile/test/fixtures/`;
const CITY = "João Pessoa";
/** Far enough for the recordings to stay ahead of any test run. */
const EVENTS = [
  {
    title: "Forró do Sertão",
    category: "SHOW",
    venueName: "Casa do Baião",
    price: 50,
    startsAt: "2035-03-18T01:00:00Z",
  },
  {
    title: "A Moça do Farol",
    category: "THEATER",
    venueName: "Teatro do Farol",
    price: 40,
    startsAt: "2035-03-22T22:30:00Z",
  },
  {
    title: "Clássico da Praia",
    category: "SPORTS",
    venueName: "Arena da Praia",
    price: 35.5,
    startsAt: "2035-04-01T19:00:00Z",
  },
];
/** The id of no event. It becomes the number zero. */
const NOBODY = "00000000-0000-0000-0000-000000000000";
/** Opens no door. It becomes the number zero too. */
const NO_TOKEN = "not-a-token";
/** These open doors, or are others every time. */
const PASSING = [
  "code",
  "code_verifier",
  "nonce",
  "access_token",
  "refresh_token",
  "session_state",
  "sid",
  "jti",
  "at_hash",
];
const MOMENTS = ["iat", "exp", "auth_time"];
/** Ten minutes from now would be another time at each recording. */
const OPEN_UNTIL = "2035-03-18T00:10:00Z";
/** The server remembers the keys of every other recording. */
const RUN = Date.now().toString(36);
const SIGN_OF_LIFE = ":keep-alive\n\n";
const recordings = new Map();
const seen = new Map();

await publishWhatIsMissing();
await sellASeat("Forró do Sertão");

const SHOWCASE = "/api/catalog/events";
await record("showcase", `${SHOWCASE}?city=joao+pessoa&page=0&size=12`, 200);
await record("showcase_second_page", `${SHOWCASE}?city=joao+pessoa&page=1&size=2`, 200);
await record("showcase_by_title", `${SHOWCASE}?q=sertao&page=0&size=12`, 200);
await record("showcase_by_category", `${SHOWCASE}?category=THEATER&city=joao+pessoa&page=0&size=12`, 200);
await record("showcase_nothing_found", `${SHOWCASE}?q=nenhum+tem+este+nome&page=0&size=12`, 200);
await record("showcase_refused", `${SHOWCASE}?page=0&size=51`, 400);

const [event] = recordings.get("showcase_by_title").body.events;
const SEATS = `/api/booking/events/${event.id}/seats`;
await record("event", `${SHOWCASE}/${event.id}`, 200);
await record("event_not_found", `${SHOWCASE}/${NOBODY}`, 404);
await record("event_seats", SEATS, 200);
await recordLive("event_seats_live", `${SEATS}/stream`, secondThoughts());

const { code, verifier } = await signIn("cliente");
const given = await recordForm("login", "token", 200, {
  grant_type: "authorization_code",
  code,
  code_verifier: verifier,
  redirect_uri: RETURN_ADDRESS,
});
await recordHolds(given.access_token);
const renewed = await recordForm("login_renewed", "token", 200, {
  grant_type: "refresh_token",
  refresh_token: given.refresh_token,
});
await recordForm("login_ended", "logout", 204, { refresh_token: renewed.refresh_token });
await recordForm("login_refused", "token", 400, { grant_type: "refresh_token", refresh_token: NO_TOKEN });

save();

/** The recordings are of these events alone: another one in the same city would show up in them. */
async function publishWhatIsMissing() {
  const { body } = await call("GET", `/api/catalog/events?city=${encodeURIComponent(CITY)}&size=50`);
  const there = body.events.map((event) => event.title);
  const strangers = there.filter((title) => EVENTS.every((event) => event.title !== title));
  expect(strangers.length === 0, `só os eventos deste script em ${CITY}, e há também: ${strangers.join(", ")}`);
  const missing = EVENTS.filter((event) => !there.includes(event.title));
  if (missing.length > 0) {
    const organizer = await login("organizador");
    for (const { title, ...details } of missing) {
      await publishEvent(organizer, title, { title, city: CITY, ...details });
      console.log(`publicado: ${title}`);
    }
  }
}

/** Somebody has to have bought one, for the app to hear that it is taken. Once is enough for every recording. */
async function sellASeat(title) {
  const found = await call("GET", `/api/catalog/events?q=${encodeURIComponent(title)}`);
  const [{ id }] = found.body.events;
  const sold = async () => {
    const { body } = await call("GET", `/api/booking/events/${id}/seats`);
    return body.sectors.flatMap((sector) => sector.seats).some((seat) => seat.status === "SOLD");
  };
  if (await sold()) {
    return;
  }
  expect(!REAL_MAIL, "o MAIL_HOST do .env é um servidor de verdade, e esta compra mandaria um e-mail por ele");
  await buyTickets(await login("cliente"), { id }, ["FULL"]);
  await waitFor("o assento comprado aparecer como vendido", sold);
  console.log(`vendido: um assento de ${title}`);
}

/** A hold from the beginning to the end, and all the ways of not getting one. Each step counts on the one before. */
async function recordHolds(token) {
  const HOLDS = "/api/booking/holds";
  const taken = recordings
    .get("event_seats")
    .body.sectors.flatMap((sector) => sector.seats)
    .find((seat) => seat.status === "SOLD").seatId;
  const free = await freeSeats(event, 5);
  const ask = (name, status, key, seatIds, more = {}) =>
    record(name, HOLDS, status, { method: "POST", token, key, json: { eventId: event.id, seatIds }, ...more });

  await ask("hold_signed_out", 401, "first", free.slice(0, 2), { token: undefined });
  await ask("hold_seat_taken", 409, "taken", [taken]);
  await ask("hold_over_the_limit", 422, "many", free);
  await record("hold_unknown", `${HOLDS}/${NOBODY}`, 404, { token });
  const { holdId } = await ask("hold", 201, "first", free.slice(0, 2));
  const HOLD = `${HOLDS}/${holdId}`;
  await ask("hold_again", 201, "first", free.slice(0, 2), { after: "hold" });
  await ask("hold_active", 409, "second", free.slice(2, 3), { after: "hold" });
  await record("hold_found", HOLD, 200, { token, after: "hold" });
  await record("hold_released", HOLD, 204, { method: "DELETE", token, after: "hold" });
  await record("hold_released_again", HOLD, 409, { method: "DELETE", token, after: "hold_released" });
  await record("hold_over", HOLD, 200, { token, after: "hold_released" });
}

/**
 * Asks, and keeps the answer. A request may be a form, or JSON; it may come from someone who is in, with a key that makes
 * it safe to repeat; and its answer may only be this one after another request.
 */
async function record(name, path, status, { method = "GET", form, token, key, json, after } = {}) {
  const request = `${method} ${path}`;
  const answer = await fetch(`${BASE}${path}`, {
    method,
    headers: {
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...(key ? { "Idempotency-Key": `${key}-${RUN}` } : {}),
      ...(json ? { "Content-Type": "application/json" } : {}),
    },
    body: form ? new URLSearchParams(form) : json && JSON.stringify(json),
  });
  expect(answer.status === status, `${request} devia dar ${status}, deu ${answer.status}`);
  // A price goes as 50.00, and would become 50 in the hands of JSON.parse
  const asWritten = (_, value, { source }) => (typeof value === "number" ? JSON.rawJSON(source) : value);
  const text = await answer.text();
  const body = text ? JSON.parse(text, asWritten) : null;
  const contentType = answer.headers.get("content-type");
  recordings.set(name, { request, after, signed: token && true, key, form, json, status, contentType, body });
  return body;
}

/** Keycloak is asked in forms, by the client of the app. */
function recordForm(name, path, status, form) {
  return record(name, `${LOGIN_PATH}/${path}`, status, { method: "POST", form: { client_id: APP_CLIENT, ...form } });
}

/** Does one thing after the other, each one as soon as the stream has told the one before. */
async function recordLive(name, path, steps) {
  const answer = await fetch(`${BASE}${path}`, {
    headers: { Accept: "text/event-stream" },
    signal: AbortSignal.timeout(30_000),
  });
  expect(answer.status === 200, `GET ${path} devia dar 200, deu ${answer.status}`);
  const left = [...steps];
  let body = "";
  for await (const piece of answer.body.pipeThrough(new TextDecoderStream())) {
    body += piece; // The first one only says that the stream is open: from there on nothing is missed
    const told = body.endsWith("\n\n") ? body.split("event:").length - 1 : -1;
    if (told === steps.length) {
      break;
    }
    if (told === steps.length - left.length) {
      await left.shift()();
    }
  }
  recordings.set(name, {
    request: `GET ${path}`,
    status: 200,
    contentType: answer.headers.get("content-type"),
    // How many signs of life come in between is up to the clock: the first one is enough
    body: SIGN_OF_LIFE + body.replaceAll(SIGN_OF_LIFE, ""),
  });
}

/** Somebody takes a seat, and then lets it go: the event ends up as it was. */
function secondThoughts() {
  let customer;
  let hold;
  return [
    async () => {
      customer = await login("cliente");
      hold = await call("POST", "/api/booking/holds", {
        token: customer,
        headers: { "Idempotency-Key": crypto.randomUUID() },
        body: { eventId: event.id, seatIds: await freeSeats(event, 1) },
      });
      expect(hold.status === 201, `segurar um assento deu ${hold.status}`);
    },
    async () => {
      const released = await call("DELETE", `/api/booking/holds/${hold.body.holdId}`, { token: customer });
      expect(released.status === 204, `soltar o assento deu ${released.status}`);
    },
  ];
}

/** All or nothing: a recording that failed halfway leaves the old ones alone. */
function save() {
  for (const file of readdirSync(FIXTURES).filter((name) => name.endsWith(".json"))) {
    rmSync(FIXTURES + file);
  }
  const ids = new Map([[NOBODY, numberOf(0)]]);
  for (const [name, recording] of recordings) {
    writeFileSync(`${FIXTURES}${name}.json`, `${numbered(JSON.stringify(recording, disguised, 2), ids)}\n`);
    console.log(`gravado: ${name}.json`);
  }
}

/** The id_token is saved open, as what it says of the person: the test closes it again. */
function disguised(key, value) {
  if (key === "id_token") {
    return JSON.parse(Buffer.from(value.split(".")[1], "base64url").toString());
  }
  if (MOMENTS.includes(key)) {
    return 0;
  }
  if (key === "expiresAt") {
    return OPEN_UNTIL;
  }
  if (PASSING.includes(key)) {
    seen.set(key, seen.get(key) ?? [NO_TOKEN]);
    if (!seen.get(key).includes(value)) {
      seen.get(key).push(value);
    }
    return `${key}-${seen.get(key).indexOf(value)}`;
  }
  return value;
}

/** Every database gives the events other ids. */
function numbered(json, ids) {
  return json.replace(/[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}/g, (id) => {
    if (!ids.has(id)) {
      ids.set(id, numberOf(ids.size));
    }
    return ids.get(id);
  });
}

function numberOf(position) {
  return `00000000-0000-4000-8000-${String(position).padStart(12, "0")}`;
}
