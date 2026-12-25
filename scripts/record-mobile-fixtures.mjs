#!/usr/bin/env node
// Records what the API answers, for the contract test of the phone app (docs/mobile/04-code-standards.md, 6):
// node scripts/record-mobile-fixtures.mjs
//
// It publishes a few events in João Pessoa (only the ones that are not there yet), asks the gateway what the app asks and
// saves each answer in mobile/test/fixtures/. To have something to hear from the live seats, it holds a seat and lets it
// go. Ids are numbered as they appear, so recording again changes only what the API changed.
//
// It reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { readdirSync, rmSync, writeFileSync } from "node:fs";
import { BASE, ROOT, call, expect, freeSeats, login, publishEvent } from "./lib/stack.mjs";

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
const SIGN_OF_LIFE = ":keep-alive\n\n";
const recordings = new Map();

await publishWhatIsMissing();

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

async function record(name, path, status) {
  const answer = await fetch(`${BASE}${path}`);
  expect(answer.status === status, `GET ${path} devia dar ${status}, deu ${answer.status}`);
  // A price goes as 50.00, and would become 50 in the hands of JSON.parse
  const asWritten = (_, value, { source }) => (typeof value === "number" ? JSON.rawJSON(source) : value);
  recordings.set(name, {
    request: `GET ${path}`,
    status,
    contentType: answer.headers.get("content-type"),
    body: JSON.parse(await answer.text(), asWritten),
  });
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
    writeFileSync(`${FIXTURES}${name}.json`, `${numbered(JSON.stringify(recording, null, 2), ids)}\n`);
    console.log(`gravado: ${name}.json`);
  }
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
