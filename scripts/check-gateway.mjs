#!/usr/bin/env node
// Checks the gateway in front of the two booking instances on the compose stack (T4.4):
// node scripts/check-gateway.mjs
//
// 1. The gateway's barriers: no token, a forged token, a token without the role, routes it does not expose.
// 2. The live map through nginx and the gateway (SSE): two streams, one on each instance, see a hold made on either.
// 3. Many holds race for one seat across both instances: exactly one gets it.
// 4. Holds take a burst of 10 per user: the rest get 429 with Problem Details.
// 5. Each booking instance goes down in turn and the site keeps answering. This stops and starts booking-service-1
//    and booking-service-2.
//
// It reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { BASE, call, compose, expect, health, login, publishEvent, sleep, waitFor } from "./lib/stack.mjs";

const RACERS = 16;
const BURST = 10;
const PER_SECOND = 5;
const BURST_REQUESTS = 30;

const organizer = await login("organizador");
const customer = await login("cliente");
const gate = await login("portaria");

await gatewayBarriers();
const event = await publishEvent(organizer, "Marco 4");
console.log(`evento ${event.id} publicado com ${event.seats.length} assentos`);
await liveMapThroughTheGateway(event.seats[0].seatId);
await raceForOneSeat(event.seats[1].seatId);
await burstOfHolds();
await eachInstanceGoesDown([event.seats[2].seatId, event.seats[3].seatId]);
console.log("tudo certo");

// --- Scenarios -------------------------------------------------------------------------------------------------

/** What never reaches a service: the gateway answers it itself, as Problem Details. */
async function gatewayBarriers() {
  const anonymous = await call("POST", "/api/booking/holds", { body: {} });
  expectProblem(anonymous, 401, "unauthenticated");
  expect(anonymous.headers.get("www-authenticate") === "Bearer", "o 401 pede um token Bearer");

  const forged = await call("GET", "/api/booking/orders", { token: "not-a-jwt" });
  expectProblem(forged, 401, "unauthenticated");
  expect(
    forged.headers.get("www-authenticate") === 'Bearer error="invalid_token"',
    "o 401 do token falso diz invalid_token",
  );

  // The bank simulator has no login of its own: only the gateway keeps the chaos switch for admins
  expectProblem(await call("PUT", "/api/psp/chaos", { token: customer, body: {} }), 403, "forbidden");

  const charge = crypto.randomUUID();
  for (const path of [
    "/api/payments/webhooks/psp",
    "/api/psp/charges",
    `/api/psp/charges/${charge}/cancel`,
    `/api/psp/charges/${charge}/refunds`,
  ]) {
    expectProblem(await call("POST", path, { token: organizer, body: {} }), 404, "not-found");
  }
  console.log("ok  barreiras do gateway: sem token 401, token falso 401, caos sem admin 403, rotas internas 404");
}

/**
 * Two live maps opened one after the other land on different instances (the load balancer takes turns). A hold
 * made through the gateway lands on one of them, and Kafka tells the other, so both streams see it.
 */
async function liveMapThroughTheGateway(seat) {
  const streams = [await openLiveMap(event.id), await openLiveMap(event.id)];
  try {
    const hold = await holdSeats(customer, [seat]);
    expect(hold.status === 201, `segurar o assento deu ${hold.status}`);
    for (const [index, stream] of streams.entries()) {
      await stream.sees(seat, "HELD", `o mapa ao vivo ${index + 1} ver o assento HELD`);
    }
    const released = await call("DELETE", `/api/booking/holds/${hold.body.holdId}`, { token: customer });
    expect(released.status === 204, `soltar o hold deu ${released.status}`);
    for (const [index, stream] of streams.entries()) {
      await stream.sees(seat, "AVAILABLE", `o mapa ao vivo ${index + 1} ver o assento AVAILABLE`);
    }
  } finally {
    streams.forEach((stream) => stream.close());
  }
  console.log("ok  mapa ao vivo pelo nginx e pelo gateway: os 2 streams viram HELD e depois AVAILABLE na hora");
}

/** Two buyers fire at the same seat at once, spread over both instances by the load balancer. */
async function raceForOneSeat(seat) {
  const buyers = [customer, organizer];
  const answers = await Promise.all(
    Array.from({ length: RACERS }, (_, index) => holdSeats(buyers[index % buyers.length], [seat])),
  );
  const won = answers.flatMap((answer, index) => (answer.status === 201 ? [{ answer, index }] : []));
  const refused = answers.filter((answer) => answer.status === 409);
  expect(won.length === 1, `só 1 hold pode levar o assento, levaram ${won.length} (${statuses(answers)})`);
  expect(refused.length === RACERS - 1, `os outros ${RACERS - 1} recebem 409, vieram ${statuses(answers)}`);
  await expectSeat(seat, "HELD");

  const [{ answer, index }] = won;
  const winner = buyers[index % buyers.length];
  const released = await call("DELETE", `/api/booking/holds/${answer.body.holdId}`, { token: winner });
  expect(released.status === 204, `soltar o hold vencedor deu ${released.status}`);
  await expectSeat(seat, "AVAILABLE");
  console.log(`ok  corrida pelo mesmo assento: ${RACERS} pedidos nas 2 instâncias, 1 hold e ${RACERS - 1} recusas (409)`);
}

/**
 * One user fires 30 holds at once. The bucket holds 10 tokens and counts time in whole seconds, so up to 15 get
 * through when the burst crosses into the next second. Those reach booking, which refuses the empty body (400).
 */
async function burstOfHolds() {
  const answers = await Promise.all(
    Array.from({ length: BURST_REQUESTS }, () => call("POST", "/api/booking/holds", { token: gate, body: {} })),
  );
  const passed = answers.filter((answer) => answer.status !== 429);
  const limited = answers.filter((answer) => answer.status === 429);
  expect(
    passed.length >= BURST && passed.length <= BURST + PER_SECOND,
    `de ${BURST_REQUESTS} holds de uma vez, passam de ${BURST} a ${BURST + PER_SECOND}; passaram ${passed.length}`,
  );
  expect(
    passed.every((answer) => answer.status === 400),
    `os que passam chegam ao booking e voltam 400, vieram ${statuses(passed)}`,
  );
  expectProblem(limited[0], 429, "too-many-requests");
  expect(limited[0].headers.get("retry-after") === "1", "o 429 diz para tentar de novo em 1 segundo");
  console.log(
    `ok  limite por usuário: ${passed.length} de ${BURST_REQUESTS} passaram, ${limited.length} receberam 429` +
      " com Retry-After",
  );
}

/** With one instance stopped, the gateway skips it: the retry covers the seconds before the health check does. */
async function eachInstanceGoesDown(seats) {
  const instances = ["booking-service-1", "booking-service-2"];
  for (const [index, down] of instances.entries()) {
    const up = instances[1 - index];
    compose("stop", down);
    try {
      const maps = [];
      for (let request = 0; request < 6; request++) {
        maps.push((await call("GET", `/api/booking/events/${event.id}/seats`)).status);
      }
      expect(maps.every((status) => status === 200), `com ${down} fora, o mapa respondeu ${maps.join(", ")}`);
      const hold = await holdSeats(customer, [seats[index]]);
      expect(hold.status === 201, `com ${down} fora, segurar deu ${hold.status}: ${JSON.stringify(hold.body)}`);
      const released = await call("DELETE", `/api/booking/holds/${hold.body.holdId}`, { token: customer });
      expect(released.status === 204, `com ${down} fora, soltar o hold deu ${released.status}`);
    } finally {
      compose("start", down);
    }
    await waitFor(`${down} voltar saudável`, async () => health(down) === "healthy", 180_000);
    // The gateway's health check looks at each instance every 5s
    await sleep(6_000);
    console.log(`ok  ${down} fora do ar: mapa e hold seguiram pela ${up}, e ${down} voltou`);
  }
}

// --- Steps -----------------------------------------------------------------------------------------------------

function holdSeats(token, seatIds) {
  return call("POST", "/api/booking/holds", {
    token,
    headers: { "Idempotency-Key": crypto.randomUUID() },
    body: { eventId: event.id, seatIds },
  });
}

async function expectSeat(seatId, status) {
  await waitFor(`o assento ficar ${status}`, async () => {
    const map = (await call("GET", `/api/booking/events/${event.id}/seats`)).body;
    return map.sectors.flatMap((sector) => sector.seats).find((seat) => seat.seatId === seatId)?.status === status;
  });
}

/** Opens the live map and keeps every seats-changed event that arrives. */
async function openLiveMap(eventId) {
  const abort = new AbortController();
  const response = await fetch(`${BASE}/api/booking/events/${eventId}/seats/stream`, {
    headers: { Accept: "text/event-stream" },
    signal: abort.signal,
  });
  expect(
    response.status === 200 && response.headers.get("content-type")?.startsWith("text/event-stream"),
    `abrir o mapa ao vivo deu ${response.status}`,
  );
  const changes = [];
  const reading = (async () => {
    const decoder = new TextDecoder();
    let buffer = "";
    for await (const chunk of response.body) {
      buffer += decoder.decode(chunk, { stream: true }).replaceAll("\r\n", "\n");
      for (let end = buffer.indexOf("\n\n"); end >= 0; end = buffer.indexOf("\n\n")) {
        const block = buffer.slice(0, end);
        buffer = buffer.slice(end + 2);
        if (/^event:\s*seats-changed$/m.test(block)) {
          const data = block
            .split("\n")
            .filter((line) => line.startsWith("data:"))
            .map((line) => line.slice(5).trim())
            .join("\n");
          changes.push(JSON.parse(data));
        }
      }
    }
  })().catch(() => {
    // The stream ends when the check closes it
  });
  return {
    async sees(seatId, status, description) {
      await waitFor(
        description,
        async () =>
          changes.some((change) => change.seats.some((seat) => seat.seatId === seatId && seat.status === status)),
        15_000,
      );
    },
    close() {
      abort.abort();
      return reading;
    },
  };
}

function expectProblem(response, status, type) {
  expect(response.status === status, `esperava ${status}, veio ${response.status}: ${JSON.stringify(response.body)}`);
  expect(
    response.headers.get("content-type")?.startsWith("application/problem+json"),
    `o ${status} vem em Problem Details`,
  );
  expect(response.body?.type === `urn:soldout:problem:${type}`, `o ${status} é do tipo ${type}`);
}

function statuses(answers) {
  const counts = {};
  for (const answer of answers) {
    counts[answer.status] = (counts[answer.status] ?? 0) + 1;
  }
  return Object.entries(counts)
    .map(([status, count]) => `${count}x ${status}`)
    .join(", ");
}
