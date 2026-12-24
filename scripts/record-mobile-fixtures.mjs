#!/usr/bin/env node
// Records what the API answers, for the contract test of the phone app (docs/mobile/04-code-standards.md, 6):
// node scripts/record-mobile-fixtures.mjs
//
// It publishes a few events in João Pessoa (only the ones that are not there yet), asks the gateway what the app asks and
// saves each answer in mobile/test/fixtures/. Ids are numbered as they appear, so recording again changes only what the
// API changed.
//
// It reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { readdirSync, rmSync, writeFileSync } from "node:fs";
import { BASE, ROOT, call, expect, login, publishEvent } from "./lib/stack.mjs";

const FIXTURES = `${ROOT}mobile/test/fixtures/`;
const CITY = "João Pessoa";
/** Far enough for the recordings to stay ahead of any test run. */
const EVENTS = [
  { title: "Forró do Sertão", category: "SHOW", venueName: "Casa do Baião", price: 50, startsAt: "2035-03-18T01:00:00Z" },
  { title: "A Moça do Farol", category: "THEATER", venueName: "Teatro do Farol", price: 40, startsAt: "2035-03-22T22:30:00Z" },
  { title: "Clássico da Praia", category: "SPORTS", venueName: "Arena da Praia", price: 35.5, startsAt: "2035-04-01T19:00:00Z" },
];
const recordings = new Map();

await publishWhatIsMissing();

const SHOWCASE = "/api/catalog/events";
await record("showcase", `${SHOWCASE}?city=joao+pessoa&page=0&size=12`, 200);
await record("showcase_second_page", `${SHOWCASE}?city=joao+pessoa&page=1&size=2`, 200);
await record("showcase_by_title", `${SHOWCASE}?q=sertao&page=0&size=12`, 200);
await record("showcase_by_category", `${SHOWCASE}?category=THEATER&city=joao+pessoa&page=0&size=12`, 200);
await record("showcase_nothing_found", `${SHOWCASE}?q=nenhum+tem+este+nome&page=0&size=12`, 200);
await record("showcase_refused", `${SHOWCASE}?page=0&size=51`, 400);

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

/** All or nothing: a recording that failed halfway leaves the old ones alone. */
function save() {
  for (const file of readdirSync(FIXTURES).filter((name) => name.endsWith(".json"))) {
    rmSync(FIXTURES + file);
  }
  const ids = new Map();
  for (const [name, recording] of recordings) {
    writeFileSync(`${FIXTURES}${name}.json`, `${numbered(JSON.stringify(recording, null, 2), ids)}\n`);
    console.log(`gravado: ${name}.json`);
  }
}

/** Every database gives the events other ids. */
function numbered(json, ids) {
  return json.replace(/[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}/g, (id) => {
    if (!ids.has(id)) {
      ids.set(id, String(ids.size + 1).padStart(12, "0"));
    }
    return `00000000-0000-4000-8000-${ids.get(id)}`;
  });
}
