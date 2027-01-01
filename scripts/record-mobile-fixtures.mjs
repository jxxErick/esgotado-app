#!/usr/bin/env node
// Records what the API answers, for the contract test of the phone app (docs/mobile/04-code-standards.md, 6):
// node scripts/record-mobile-fixtures.mjs
//
// It publishes a few events in João Pessoa (only the ones that are not there yet), asks the gateway what the app asks and
// saves each answer in mobile/test/fixtures/. To have something to hear from the live seats, it holds a seat and lets it
// go. To hear from the login, it signs in as the demo customer, and out; in the meantime it holds seats and hears every no
// that there is, one of them for a seat that it bought the first time. It also places an order with a coupon, and leaves
// the Pix to run out: ten minutes later the seats are back on sale. And it goes through the line of an event in Recife,
// whose pass is good for a quarter of an hour: only then can it record again. At the gate it reads two tickets that it
// has just bought, because each one is good only once. Ids and tokens are numbered as they appear, so recording again
// changes only what the API changed, and no token is saved.
//
// It reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { readdirSync, rmSync, writeFileSync } from "node:fs";
import { APP_CLIENT, LOGIN_PATH, RETURN_ADDRESS, signIn } from "./lib/app-login.mjs";
import {
  BASE,
  REAL_MAIL,
  ROOT,
  awaitPayment,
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
/** The only one with a line. It is in another city, for the showcase of the others to be the same without it. */
const LINED = {
  title: "Festival da Varanda",
  description: "Oito bandas em um dia só, do meio da tarde até a meia-noite.",
  category: "FESTIVAL",
  city: "Recife",
  venueName: "Parque do Cais",
  price: 80,
  startsAt: "2035-04-07T18:00:00Z",
  waitingRoom: { enabled: true, batchSize: 1, intervalSeconds: 10 },
};
/** The hour that the recordings give it. */
const GATED_AT = "2035-04-13T23:30:00Z";
/**
 * Where the gate works. It hears only of the fifty events that come first, so this one is always tomorrow. Each recording
 * uses up two of its tickets.
 */
const GATED = {
  title: "Riso Solto",
  category: "COMEDY",
  city: "Recife",
  venueName: "Teatro da Esquina",
  price: 45,
  rowCount: 4,
  seatsPerRow: 10,
  startsAt: new Date(Date.now() + 86_400_000).toISOString().slice(0, 11) + GATED_AT.slice(11),
};
/** Bought once, and never again: the seats of this one are the ones that the recordings count on. */
const BOUGHT = "Forró do Sertão";
/** Where the orders are placed, and left to run out. */
const ORDERED = "Clássico da Praia";
const COUPON = { code: "ROCK10", percentOff: 10, maxUses: 10_000 };
/** The id of no event. It becomes the number zero. */
const NOBODY = "00000000-0000-0000-0000-000000000000";
/** Opens no door. It becomes the number zero too. */
const NO_TOKEN = "not-a-token";
/** These open doors, or are others every time. */
const PASSING = ["code", "code_verifier", "nonce", "refresh_token", "session_state", "sid", "jti", "at_hash", "pass"];
/** Without its signature, a token opens nothing: what is left is what it says of the person. */
const TOKENS = ["access_token", "id_token"];
const MOMENTS = ["iat", "exp", "auth_time"];
/** Ten minutes from now would be another time at each recording. */
const TIMES = {
  createdAt: "2035-03-18T00:00:00Z",
  approvedAt: "2035-03-18T00:01:00Z",
  confirmedAt: "2035-03-18T00:01:00Z",
  checkedInAt: "2035-03-18T00:05:00Z",
  expiresAt: "2035-03-18T00:10:00Z",
  passExpiresAt: "2035-03-18T00:15:00Z",
  // The whole wait, and not what was left of it
  estimatedWaitSeconds: LINED.waitingRoom.intervalSeconds,
  retryAfterSeconds: LINED.waitingRoom.intervalSeconds,
};
/** The server remembers the keys of every other recording. */
const RUN = Date.now().toString(36);
const SIGN_OF_LIFE = ":keep-alive\n\n";
const HOLDS = "/api/booking/holds";
const ORDERS = "/api/booking/orders";
const PAYMENTS = "/api/payments/orders";
const TICKETS = "/api/booking/tickets";
const LINES = "/api/booking/waiting-room";
const CHECK_INS = "/api/booking/check-ins";
const recordings = new Map();
const seen = new Map();

expect(!REAL_MAIL, "o MAIL_HOST do .env é um servidor de verdade, e as compras daqui mandariam e-mails por ele");
await publishWhatIsMissing();
await sellASeat(BOUGHT);
await giveADiscount(ORDERED);
await nothingLeftToPay(ORDERED);
await nobodyInTheLine(LINED.title);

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
await recordOrders(given.access_token);
await recordLine(given.access_token);
const renewed = await recordForm("login_renewed", "token", 200, {
  grant_type: "refresh_token",
  refresh_token: given.refresh_token,
});
await recordForm("login_ended", "logout", 204, { refresh_token: renewed.refresh_token });
await recordForm("login_refused", "token", 400, { grant_type: "refresh_token", refresh_token: NO_TOKEN });
await recordGate(given.access_token);

save();

/** The recordings are of these events alone: another one in the same city would show up in them. */
async function publishWhatIsMissing() {
  const { body } = await call("GET", `/api/catalog/events?city=${encodeURIComponent(CITY)}&size=50`);
  const there = body.events.map((event) => event.title);
  const strangers = there.filter((title) => EVENTS.every((event) => event.title !== title));
  expect(strangers.length === 0, `só os eventos deste script em ${CITY}, e há também: ${strangers.join(", ")}`);
  const missing = EVENTS.filter((event) => !there.includes(event.title));
  if (!(await idOf(LINED.title))) {
    missing.push(LINED);
  }
  if (!(await idOf(GATED.title, GATED.startsAt))) {
    missing.push(GATED);
  }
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
  await buyTickets(await login("cliente"), { id }, ["FULL"]);
  await waitFor("o assento comprado aparecer como vendido", sold);
  console.log(`vendido: um assento de ${title}`);
}

/** The coupon is of the event, and stays there from one recording to the next. */
async function giveADiscount(title) {
  const organizer = await login("organizador");
  const coupons = `/api/booking/events/${await idOf(title)}/coupons`;
  const { body } = await call("GET", coupons, { token: organizer });
  if (body.some((coupon) => coupon.code === COUPON.code)) {
    return;
  }
  const created = await call("POST", coupons, { token: organizer, body: COUPON });
  expect(created.status === 201, `criar o cupom deu ${created.status}`);
  console.log(`criado: o cupom ${COUPON.code} de ${title}`);
}

/** The order of the last recording keeps the person from placing another one, until its time is up. */
async function nothingLeftToPay(title) {
  const { body } = await call("GET", "/api/booking/orders", { token: await login("cliente") });
  const left = body.find((order) => order.eventTitle === title && order.status === "PENDING_PAYMENT");
  const until = left && new Date(left.expiresAt).toLocaleTimeString("pt-BR");
  expect(!left, `a última gravação deixou um Pix esperando em ${title}: tente de novo depois das ${until}`);
}

/** The pass of the last recording would open the seats at once, with no line to go through. */
async function nobodyInTheLine(title) {
  const { status, body } = await call("GET", `${LINES}/${await idOf(title)}`, { token: await login("cliente") });
  const until = body.passExpiresAt && new Date(body.passExpiresAt).toLocaleTimeString("pt-BR");
  expect(status === 404, `a última gravação deixou o cliente na fila de ${title}: tente de novo depois das ${until}`);
}

/** The next event with this title, or nothing when there is none until then. */
async function idOf(title, until = "2036-01-01T00:00:00Z") {
  const { body } = await call("GET", `/api/catalog/events?q=${encodeURIComponent(title)}`);
  return body.events.find((event) => Date.parse(event.startsAt) <= Date.parse(until))?.id;
}

/** A hold from the beginning to the end, and all the ways of not getting one. Each step counts on the one before. */
async function recordHolds(token) {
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
  await record("order_too_late", ORDERS, 409, {
    method: "POST",
    token,
    json: { holdId, tickets: [{ seatId: free[0], type: "FULL" }], paymentMethod: "PIX" },
    after: "hold_released",
  });
}

/** From the seats to the Pix, with a coupon on the way. Next to it, an order of long ago, which was paid: its ticket. */
async function recordOrders(token) {
  const { body: all } = await call("GET", ORDERS, { token });
  const paid = all.find((order) => order.eventTitle === BOUGHT && order.status === "CONFIRMED");
  /** The customer bought other things on this PC. */
  const only = (...ids) => ({ keep: (order) => ids.includes(order.orderId) });

  await record("orders_signed_out", ORDERS, 401);
  await record("orders", ORDERS, 200, { token, ...only(paid.orderId) });
  await record("order_confirmed", `${ORDERS}/${paid.orderId}`, 200, { token });
  await record("order_unknown", `${ORDERS}/${NOBODY}`, 404, { token });
  await record("payment_unknown", `${PAYMENTS}/${NOBODY}`, 404, { token });

  const eventId = await idOf(ORDERED);
  await record("event_seats_to_order", `/api/booking/events/${eventId}/seats`, 200);
  const seatIds = await freeSeats({ id: eventId }, 2);
  const hold = { method: "POST", token, key: "to-order", json: { eventId, seatIds } };
  const { holdId } = await record("hold_to_order", HOLDS, 201, hold);
  const priced = (name, coupon, status) =>
    record(name, `${HOLDS}/${holdId}?coupon=${coupon}`, status, { token, after: "hold_to_order" });
  await priced("hold_with_coupon", COUPON.code.toLowerCase(), 200);
  await priced("hold_with_wrong_coupon", "NAOEXISTE", 422);

  const place = (name, after, types, choice) => {
    const tickets = seatIds.map((seatId, index) => ({ seatId, type: types[index] }));
    return record(name, ORDERS, 201, { method: "POST", token, json: { holdId, tickets, ...choice }, after });
  };
  const chosen = { paymentMethod: "PIX", couponCode: COUPON.code };
  const { orderId } = await place("order", "hold_to_order", ["FULL", "HALF"], chosen);
  // Whatever it asks for now, the hold has already become that one
  await place("order_again", "order", ["FULL", "FULL"], { paymentMethod: "CARD" });
  await record("hold_is_an_order", `${HOLDS}/${holdId}`, 409, { method: "DELETE", token, after: "order" });
  await record("order_waiting", `${ORDERS}/${orderId}`, 200, { token, after: "order" });
  await record("orders_with_another", ORDERS, 200, { token, after: "order", ...only(orderId, paid.orderId) });
  await awaitPayment(token, orderId, ["AWAITING_PAYMENT"]);
  await record("payment", `${PAYMENTS}/${orderId}`, 200, { token, after: "order" });

  await record("tickets_signed_out", TICKETS, 401);
  await record("tickets", TICKETS, 200, { token, ...only(paid.orderId) });
}

/** From the end of a line to the seats that it leads to. */
async function recordLine(token) {
  const eventId = await idOf(LINED.title);
  const LINE = `${LINES}/${eventId}`;
  await record("showcase_with_a_line", `${SHOWCASE}?q=varanda&page=0&size=12`, 200);
  await record("event_with_a_line", `${SHOWCASE}/${eventId}`, 200);
  await record("event_seats_after_the_line", `/api/booking/events/${eventId}/seats`, 200);
  await record("line_signed_out", `${LINE}/join`, 401, { method: "POST", json: {} });
  await record("line_not_in_it", LINE, 404, { token });
  await record("line_that_is_not_there", `${LINES}/${event.id}/join`, 422, { method: "POST", token, json: {} });

  // Whoever finds nobody there goes in at once. Behind somebody, there is a wait to be told of
  const turnOf = (who) => async () => (await call("GET", LINE, { token: who })).body.state === "ADMITTED";
  const doorman = await login("portaria");
  await call("POST", `${LINE}/join`, { token: doorman });
  await waitFor("a portaria passar pela fila", turnOf(doorman));
  await record("line_joined", `${LINE}/join`, 200, { method: "POST", token, json: {} });
  await record("line_waiting", LINE, 200, { token, after: "line_joined" });
  await waitFor("a vez na fila", turnOf(token));
  const { pass } = await record("line_turn", LINE, 200, { token, after: "line_waiting" });

  const hold = { method: "POST", token, json: { eventId, seatIds: await freeSeats({ id: eventId }, 1) } };
  await record("hold_without_pass", HOLDS, 403, { ...hold, key: "no-pass" });
  const { holdId } = await record("hold_with_pass", HOLDS, 201, { ...hold, key: "pass", pass, after: "line_turn" });
  const released = await call("DELETE", `${HOLDS}/${holdId}`, { token });
  expect(released.status === 204, `soltar o assento da fila deu ${released.status}`);
}

/** Two tickets of this event, one of another and one that is nothing, read by whoever works there and by who does not. */
async function recordGate(customer) {
  const eventId = await idOf(GATED.title, GATED.startsAt);
  const { body: mine } = await call("GET", TICKETS, { token: customer });
  const ofAnotherEvent = mine.find((ticket) => ticket.eventTitle === BOUGHT);
  const [whole, half] = await buyTickets(customer, { id: eventId }, ["FULL", "HALF"]);

  const { code, verifier } = await signIn("portaria");
  const { access_token: token, refresh_token } = await recordForm("login_at_the_gate", "token", 200, {
    grant_type: "authorization_code",
    code,
    code_verifier: verifier,
    redirect_uri: RETURN_ADDRESS,
  });
  const events = await record("gate_events", `${CHECK_INS}/events`, 200, {
    token,
    keep: (event) => event.eventId === eventId,
  });
  expect(events.length === 1, `${GATED.title} não está entre os eventos da portaria`);
  await record("gate_events_signed_out", `${CHECK_INS}/events`, 401);
  await record("gate_events_for_others", `${CHECK_INS}/events`, 403, { token: customer });

  const read = (name, ticket, { status = 200, gate = "Portão A", ...more } = {}) =>
    record(name, CHECK_INS, status, { method: "POST", token, json: { eventId, gate, code: ticket }, ...more });
  await read("check_in_signed_out", whole.code, { status: 401, token: undefined });
  await read("check_in_by_others", whole.code, { status: 403, token: customer });
  await read("check_in", whole.code);
  const bought = (ticket) => ticket.orderId === whole.orderId;
  await record("tickets_checked_in", TICKETS, 200, { token: customer, after: "check_in", keep: bought });
  await read("check_in_again", whole.code, { gate: "Portão B", after: "check_in" });
  await read("check_in_half", half.code);
  await read("check_in_of_another_event", ofAnotherEvent.code);
  await read("check_in_not_a_ticket", NO_TOKEN);
  const nowhere = { eventId: NOBODY, gate: "Portão A", code: NO_TOKEN };
  await record("check_in_nowhere", CHECK_INS, 404, { method: "POST", token, json: nowhere });

  const form = new URLSearchParams({ client_id: APP_CLIENT, refresh_token });
  const ended = await fetch(`${BASE}${LOGIN_PATH}/logout`, { method: "POST", body: form });
  expect(ended.status === 204, `a portaria sair do app deu ${ended.status}`);
}

/**
 * Asks, and keeps the answer. A request may be a form, or JSON; it may come from someone who is in, with a key that makes
 * it safe to repeat, or with the pass of a line; and its answer may only be this one after another request. Of a list, it
 * may keep only some.
 */
async function record(name, path, status, { method = "GET", form, token, key, pass, json, after, keep } = {}) {
  const request = `${method} ${path}`;
  const answer = await fetch(`${BASE}${path}`, {
    method,
    headers: {
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...(key ? { "Idempotency-Key": `${key}-${RUN}` } : {}),
      ...(pass ? { "X-Queue-Pass": pass } : {}),
      ...(json ? { "Content-Type": "application/json" } : {}),
    },
    body: form ? new URLSearchParams(form) : json && JSON.stringify(json),
  });
  expect(answer.status === status, `${request} devia dar ${status}, deu ${answer.status}`);
  // A price goes as 50.00, and would become 50 in the hands of JSON.parse
  const asWritten = (_, value, { source }) => (typeof value === "number" ? JSON.rawJSON(source) : value);
  const text = await answer.text();
  const everything = text ? JSON.parse(text, asWritten) : null;
  const body = keep ? everything.filter(keep) : everything;
  const contentType = answer.headers.get("content-type");
  const signed = token && true;
  const role = token && isOfTheGate(token) ? "gate" : undefined;
  recordings.set(name, { request, after, signed, role, key, pass, form, json, status, contentType, body });
  return body;
}

function isOfTheGate(token) {
  return claimsIn(token).realm_access.roles.includes("gate");
}

/** What a token says is in the middle of its three parts. */
function claimsIn(token) {
  return JSON.parse(Buffer.from(token.split(".")[1], "base64url").toString());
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

/** The tokens that say something are saved open: the test closes them again. */
function disguised(key, value) {
  if (TOKENS.includes(key)) {
    return claimsIn(value);
  }
  if (key === "roles") {
    return value.toSorted(); // Keycloak gives them in any order
  }
  if (MOMENTS.includes(key)) {
    return 0;
  }
  if (key === "startsAt" && GATED.title === (this.title ?? this.eventTitle)) {
    return GATED_AT;
  }
  if (value && key in TIMES) {
    return TIMES[key];
  }
  if (key === "pixCopyPaste") {
    // The bank writes in it the id of the charge, and a sum of everything at the end
    return value.replace(/[0-9a-f]{32}/, "0".repeat(32)).replace(/.{4}$/, "0000");
  }
  // The code of a coupon is there to be told. And who still waits for a pass has none
  if (PASSING.includes(key) && typeof value === "string" && !("percentOff" in this)) {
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
