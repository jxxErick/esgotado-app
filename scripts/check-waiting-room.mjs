#!/usr/bin/env node
// Checks the virtual queue on the compose stack (T6.5):
// node scripts/check-waiting-room.mjs
//
// 1. An event with a waiting room that lets one customer in every 6 seconds.
// 2. cliente joins an empty line and gets in with the pass; portaria and organizador join behind, at places 1 and 2.
// 3. A hold without the pass, or with someone else's, gets 403 queue-pass; with the pass it goes through.
// 4. The line moves at the event's pace with both booking instances admitting: portaria gets in one interval after
//    cliente, and organizador moves up to place 1.
// 5. The pass from another event's line holds no seats here.
//
// It reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { call, expect, login, publishEvent, waitFor } from "./lib/stack.mjs";

const INTERVAL_SECONDS = 6;

const tokens = {
  cliente: await login("cliente"),
  portaria: await login("portaria"),
  organizador: await login("organizador"),
};

const event = await publishEvent(tokens.organizador, "Marco 6", {
  waitingRoom: { enabled: true, batchSize: 1, intervalSeconds: INTERVAL_SECONDS },
});
console.log(`evento ${event.id} publicado com fila: 1 pessoa a cada ${INTERVAL_SECONDS}s`);

const first = await join(event.id, "cliente");
expect(first.state === "WAITING" && first.position === 1, `cliente devia ser o 1º, veio ${JSON.stringify(first)}`);
const clienteIn = await admitted(event.id, "cliente");
console.log(`cliente entrou na fila vazia e logo recebeu o passe (vale até ${clienteIn.expiresAt})`);

const second = await join(event.id, "portaria");
const third = await join(event.id, "organizador");
expect(second.position === 1, `portaria devia ser o 1º da fila, veio ${JSON.stringify(second)}`);
expect(third.position === 2, `organizador devia ser o 2º da fila, veio ${JSON.stringify(third)}`);
expect(
  third.estimatedWaitSeconds > second.estimatedWaitSeconds,
  `quem está atrás espera mais: ${third.estimatedWaitSeconds}s contra ${second.estimatedWaitSeconds}s`,
);
const again = await join(event.id, "portaria");
expect(again.position === 1, `entrar de novo mantém o lugar, veio ${JSON.stringify(again)}`);
console.log(
  `portaria em 1º (~${second.estimatedWaitSeconds}s) e organizador em 2º (~${third.estimatedWaitSeconds}s)`,
);

const seat = [event.seats[0].seatId];
expectQueuePass(await hold(event.id, "portaria", seat), "sem passe");
expectQueuePass(await hold(event.id, "portaria", seat, clienteIn.pass), "com o passe de outra pessoa");
const held = await hold(event.id, "cliente", seat, clienteIn.pass);
expect(held.status === 201, `cliente com o passe devia reservar, veio ${held.status}: ${JSON.stringify(held.body)}`);
const released = await call("DELETE", `/api/booking/holds/${held.body.holdId}`, { token: tokens.cliente });
expect(released.status === 204, `soltar a reserva deu ${released.status}`);
console.log("só reserva quem tem o passe: sem passe e com o passe alheio dá 403 queue-pass");

const portariaIn = await admitted(event.id, "portaria");
const gap = (portariaIn.seenAt - clienteIn.seenAt) / 1000;
expect(
  gap >= INTERVAL_SECONDS - 1 && gap <= INTERVAL_SECONDS + 3,
  `o lote seguinte veio ${gap.toFixed(1)}s depois do primeiro; o ritmo do evento é ${INTERVAL_SECONDS}s`,
);
const moved = await call("GET", `/api/booking/waiting-room/${event.id}`, { token: tokens.organizador });
expect(
  moved.body?.state === "WAITING" && moved.body.position === 1,
  `organizador devia ter subido para 1º, veio ${JSON.stringify(moved.body)}`,
);
console.log(`portaria entrou ${gap.toFixed(1)}s depois do cliente, e organizador subiu para 1º`);

const other = await publishEvent(tokens.organizador, "Marco 6 outro", {
  rowCount: 1,
  seatsPerRow: 2,
  waitingRoom: { enabled: true, batchSize: 1, intervalSeconds: 1 },
});
await join(other.id, "portaria");
const foreignPass = (await admitted(other.id, "portaria")).pass;
const foreign = await hold(event.id, "portaria", [event.seats[1].seatId], foreignPass);
expectQueuePass(foreign, "com o passe de outro evento");
expect(foreign.body.detail.includes("não vale aqui"), `a recusa explica o passe: ${foreign.body.detail}`);
console.log("o passe da fila de outro evento não reserva aqui");

console.log("tudo certo");

// --- Steps ------------------------------------------------------------------------------------------------------

async function join(eventId, who) {
  const response = await call("POST", `/api/booking/waiting-room/${eventId}/join`, { token: tokens[who] });
  expect(response.status === 200, `${who} entrar na fila deu ${response.status}: ${JSON.stringify(response.body)}`);
  return response.body;
}

/** Asks like the screen does, until the customer is let in: the pass, and when it was first seen. */
async function admitted(eventId, who) {
  return waitFor(
    `${who} receber o passe`,
    async () => {
      const response = await call("GET", `/api/booking/waiting-room/${eventId}`, { token: tokens[who] });
      expect(response.status === 200, `${who} olhar a fila deu ${response.status}`);
      const { state, pass, passExpiresAt } = response.body;
      return state === "ADMITTED" ? { pass, expiresAt: passExpiresAt, seenAt: Date.now() } : null;
    },
    (INTERVAL_SECONDS + 10) * 1000,
  );
}

function hold(eventId, who, seatIds, pass) {
  return call("POST", "/api/booking/holds", {
    token: tokens[who],
    body: { eventId, seatIds },
    headers: { "Idempotency-Key": crypto.randomUUID(), ...(pass ? { "X-Queue-Pass": pass } : {}) },
  });
}

function expectQueuePass(response, what) {
  expect(
    response.status === 403 && response.body?.type === "urn:soldout:problem:queue-pass",
    `reserva ${what} devia dar 403 queue-pass, veio ${response.status}: ${JSON.stringify(response.body)}`,
  );
}
