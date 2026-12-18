// The sale opening (docs/02-design.md §14): thousands of buyers for a few hundred seats, all clicking in the same
// second. Each buyer logs in before the opening, opens the event's map and picks the seats they want; at the opening
// they click, pick others on the map when someone was faster, and pay by card. With WAITING_ROOM=1 the event has a
// waiting room and they get in line first, as the site does. When the booking's door is full it answers 503 with
// Retry-After; the site shows "muita gente" and the buyer tries again a moment later, and so does this script.
//
// scripts/load-test.mjs creates the event and the buyers' accounts, runs this in the k6 container (BASE_URL,
// EVENT_ID, BUYERS, SEATS and WAITING_ROOM come from it) and audits the sale afterwards.

import http from "k6/http";
import exec from "k6/execution";
import { check, sleep } from "k6";
import { Counter, Trend } from "k6/metrics";

const BASE = __ENV.BASE_URL;
const EVENT_ID = __ENV.EVENT_ID;
const BUYERS = Number(__ENV.BUYERS);
const SEATS = Number(__ENV.SEATS);
const WAITING_ROOM = __ENV.WAITING_ROOM === "1";

// Keycloak spends ~150 ms of CPU on each password: the logins go 25 a second, all before the opening
const LOGIN_SECONDS = Math.ceil(BUYERS / 25);
const OPENING_DELAY_SECONDS = LOGIN_SECONDS + 20;
// Everyone clicks in the first second; after losing a seat, a buyer takes a moment to pick another
const REACTION_SECONDS = 1;
const RETHINK_SECONDS = [0.5, 1.5];
const MAX_TRIES = 20;
// How many "muita gente" answers in a row a buyer takes on one click before giving up
const MAX_BUSY = 30;
// How many seats a buyer wants, and the share of buyers who want that many: 2.1 seats on average
const PARTY_SIZES = [
  [1, 0.3],
  [2, 0.45],
  [3, 0.1],
  [4, 0.15],
];
const HALF_PRICE_SHARE = 0.25;
const PAYMENT_PATIENCE_SECONDS = 180;

if (!BASE || !EVENT_ID || !BUYERS || !SEATS) {
  throw new Error("BASE_URL, EVENT_ID, BUYERS e SEATS vêm do scripts/load-test.mjs");
}

const seatsHeld = new Counter("seats_held");
const seatsPaid = new Counter("seats_paid");
const holdConflicts = new Counter("hold_conflicts");
const buyersWithTickets = new Counter("buyers_with_tickets");
const buyersSoldOut = new Counter("buyers_sold_out");
const busyAnswers = new Counter("busy_answers");
const timeInLine = new Trend("time_in_line", true);
const timeToTickets = new Trend("time_to_tickets", true);

// A seat taken (409) and a full door (503, tried again) are answers the site expects
const holdAnswers = http.expectedStatuses(201, 409, 503);
const apiAnswers = http.expectedStatuses({ min: 200, max: 399 }, 503);

export const options = {
  scenarios: {
    opening: {
      executor: "per-vu-iterations",
      vus: BUYERS,
      iterations: 1,
      maxDuration: `${OPENING_DELAY_SECONDS + 600}s`,
    },
  },
  thresholds: {
    // RNF02: holding seats answers in under 300 ms for 95% of the clicks
    "http_req_duration{name:hold}": ["p(95)<300"],
    ...(WAITING_ROOM ? { "http_req_duration{name:queue}": ["p(95)<300"] } : {}),
    // Only the answers the site expects: no 5xx but the full door's 503, no 429, no login refused
    http_req_failed: ["rate==0"],
    // With the waiting room, nobody should hear "muita gente"
    ...(WAITING_ROOM ? { busy_answers: ["count==0"] } : {}),
    checks: ["rate==1"],
    // RNF01 seen from the buyers' side: each seat held once and paid once, all of them
    seats_held: [`count==${SEATS}`],
    seats_paid: [`count==${SEATS}`],
  },
  setupTimeout: "1m",
  summaryTrendStats: ["avg", "med", "p(90)", "p(95)", "p(99)", "max"],
};

export function setup() {
  const map = http.get(`${BASE}/api/booking/events/${EVENT_ID}/seats`);
  if (map.status !== 200) {
    throw new Error(`o mapa do evento ${EVENT_ID} deu ${map.status}`);
  }
  const opensAt = Date.now() + OPENING_DELAY_SECONDS * 1000;
  // A zero, so the count shows (and its limit holds) even when nobody is turned away
  busyAnswers.add(0);
  console.log(`As vendas abrem às ${new Date(opensAt).toISOString()}`);
  return { opensAt };
}

export default function ({ opensAt }) {
  const buyer = exec.vu.idInTest;
  sleep(((buyer - 1) / BUYERS) * LOGIN_SECONDS);
  const token = login(`comprador${String(buyer).padStart(4, "0")}`);
  if (!token) {
    return;
  }
  // The event page is open before the opening: the buyer has the seats picked, ready to click
  const wanted = partySize();
  let choice = WAITING_ROOM ? null : choose(freeSeats(token), wanted);

  sleep(Math.max(0, (opensAt - Date.now()) / 1000) + Math.random() * REACTION_SECONDS);
  const clickedAt = Date.now();
  let pass = null;
  if (WAITING_ROOM) {
    pass = waitForTurn(token);
    if (!pass) {
      return;
    }
    choice = choose(freeSeats(token), wanted);
  }

  const held = holdSeats(token, choice, wanted, pass);
  if (held) {
    payByCard(token, held, clickedAt);
  }
}

function login(username) {
  const response = http.post(
    `${BASE}/auth/realms/soldout/protocol/openid-connect/token`,
    { client_id: "soldout-cli", grant_type: "password", username, password: __ENV.DEMO_PASSWORD },
    { tags: { name: "login" } },
  );
  return check(response, { "login aceito": (r) => r.status === 200 }) ? response.json("access_token") : null;
}

/** The line of the waiting room, asked again when the answer says; returns the pass, or null. */
function waitForTurn(token) {
  const joinedAt = Date.now();
  let place = patiently(() =>
    http.post(`${BASE}/api/booking/waiting-room/${EVENT_ID}/join`, null, {
      headers: authorized(token),
      tags: { name: "queue_join" },
      responseCallback: apiAnswers,
    }),
  );
  while (check(place, { "fila respondeu": (r) => r.status === 200 }) && place.json("state") !== "ADMITTED") {
    sleep(Math.max(place.json("retryAfterSeconds") || 0, 1));
    place = patiently(() =>
      http.get(`${BASE}/api/booking/waiting-room/${EVENT_ID}`, {
        headers: authorized(token),
        tags: { name: "queue" },
        responseCallback: apiAnswers,
      }),
    );
  }
  if (place.status !== 200) {
    return null;
  }
  timeInLine.add(Date.now() - joinedAt);
  return place.json("pass");
}

/** Tries seats until it holds some or none are left; returns the hold and its seats, or null. */
function holdSeats(token, choice, wanted, pass) {
  let seatIds = choice;
  for (let attempt = 1; attempt <= MAX_TRIES; attempt++) {
    if (seatIds.length === 0) {
      buyersSoldOut.add(1);
      return null;
    }
    const headers = { ...authorized(token), "Idempotency-Key": crypto.randomUUID() };
    if (pass) {
      headers["X-Queue-Pass"] = pass;
    }
    // The same Idempotency-Key on each try after "muita gente", as the site keeps it until the hold is made
    const response = patiently(() =>
      http.post(`${BASE}/api/booking/holds`, JSON.stringify({ eventId: EVENT_ID, seatIds }), {
        headers,
        tags: { name: "hold" },
        responseCallback: holdAnswers,
      }),
    );
    const taken = response.status === 409 && response.json("type") === "urn:soldout:problem:seat-unavailable";
    if (!check(response, { "reserva feita ou assento já tomado": (r) => r.status === 201 || taken })) {
      return null;
    }
    if (response.status === 201) {
      seatsHeld.add(seatIds.length);
      return { holdId: response.json("holdId"), seatIds };
    }
    // Someone was faster: a look at the map and another pick
    holdConflicts.add(1);
    sleep(RETHINK_SECONDS[0] + Math.random() * (RETHINK_SECONDS[1] - RETHINK_SECONDS[0]));
    seatIds = choose(freeSeats(token), wanted);
  }
  check(null, { [`assento em até ${MAX_TRIES} tentativas`]: () => false });
  return null;
}

function payByCard(token, { holdId, seatIds }, clickedAt) {
  const tickets = seatIds.map((seatId) => ({ seatId, type: Math.random() < HALF_PRICE_SHARE ? "HALF" : "FULL" }));
  const placed = patiently(() =>
    http.post(`${BASE}/api/booking/orders`, JSON.stringify({ holdId, tickets, paymentMethod: "CARD" }), {
      headers: authorized(token),
      tags: { name: "order" },
      responseCallback: apiAnswers,
    }),
  );
  if (!check(placed, { "pedido aceito": (r) => r.status === 201 })) {
    return;
  }
  // The bank answers the card by itself; the order page asks every 2 seconds, as the site does
  const orderId = placed.json("orderId");
  let status = placed.json("status");
  for (let waited = 0; status === "PENDING_PAYMENT" && waited < PAYMENT_PATIENCE_SECONDS; waited += 2) {
    sleep(2);
    const order = patiently(() =>
      http.get(`${BASE}/api/booking/orders/${orderId}`, {
        headers: authorized(token),
        tags: { name: "order_status" },
        responseCallback: apiAnswers,
      }),
    );
    status = order.status === 200 ? order.json("status") : status;
  }
  if (check(status, { "pedido pago": (current) => current === "CONFIRMED" })) {
    seatsPaid.add(seatIds.length);
    buyersWithTickets.add(1);
    timeToTickets.add(Date.now() - clickedAt);
  }
}

/**
 * The free seats of the map, row by row from the stage back and each row in seat order, as the API sends them: three
 * lists, the seat's id, row and number at the same position.
 */
function freeSeats(token) {
  const map = patiently(() =>
    http.get(`${BASE}/api/booking/events/${EVENT_ID}/seats`, {
      headers: authorized(token),
      tags: { name: "map" },
      responseCallback: apiAnswers,
    }),
  );
  if (!check(map, { "mapa aberto": (r) => r.status === 200 })) {
    return { ids: [], rows: [], numbers: [] };
  }
  // GJSON filters the map in Go, and the pick works on positions in these lists: an object for each seat, in each of
  // the 5,000 buyers, left k6's heap full of scraps the garbage collector could not give back
  const free = '#(status=="AVAILABLE")#';
  return {
    ids: map.json(`sectors.#.seats.${free}.seatId`).flat(),
    rows: map.json(`sectors.#.seats.${free}.row`).flat(),
    numbers: map.json(`sectors.#.seats.${free}.number`).flat(),
  };
}

/**
 * Seats side by side in one row, starting from a row near the stage, as most buyers want; when no row has them
 * together, any free seats; when fewer are left than wanted, the ones left.
 */
function choose({ ids, rows, numbers }, wanted) {
  const count = Math.min(wanted, ids.length);
  if (count === 0) {
    return [];
  }
  const rowStarts = [];
  for (let seat = 0; seat < ids.length; seat++) {
    if (seat === 0 || rows[seat] !== rows[seat - 1]) {
      rowStarts.push(seat);
    }
  }
  const first = Math.floor(rowStarts.length * Math.random() ** 2);
  for (let offset = 0; offset < rowStarts.length; offset++) {
    const row = (first + offset) % rowStarts.length;
    const rowEnd = row + 1 < rowStarts.length ? rowStarts[row + 1] : ids.length;
    const together = [];
    for (let start = rowStarts[row]; start + count <= rowEnd; start++) {
      if (numbers[start + count - 1] - numbers[start] === count - 1) {
        together.push(start);
      }
    }
    if (together.length > 0) {
      const start = together[Math.floor(Math.random() * together.length)];
      return ids.slice(start, start + count);
    }
  }
  return ids.slice(0, count);
}

function partySize() {
  let roll = Math.random();
  for (const [size, share] of PARTY_SIZES) {
    roll -= share;
    if (roll < 0) {
      return size;
    }
  }
  return PARTY_SIZES[PARTY_SIZES.length - 1][0];
}

/**
 * Sends the request again while the booking answers that too many are waiting at its door (docs/02-design.md §14),
 * after the Retry-After and a moment to click again, as a buyer does on the site.
 */
function patiently(send) {
  let response = send();
  for (let tries = 1; busy(response); tries++) {
    busyAnswers.add(1);
    if (tries > MAX_BUSY) {
      break;
    }
    sleep(Number(response.headers["Retry-After"] || 1) + Math.random() * REACTION_SECONDS);
    response = send();
  }
  return response;
}

function busy(response) {
  return response.status === 503 && String(response.body).includes("urn:soldout:problem:busy");
}

function authorized(token) {
  return { Authorization: `Bearer ${token}`, "Content-Type": "application/json" };
}
