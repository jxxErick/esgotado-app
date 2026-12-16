#!/usr/bin/env node
// Checks the gate on the compose stack (T7.1, T7.2): node scripts/check-gate.mjs
//
// 1. Tonight's show is on the gate's list; cliente buys four tickets for it, one a meia, and one for another night.
// 2. Two gates read each ticket at the same instant, through the gateway that takes turns between both booking
//    instances: one VALID and one ALREADY_USED, which names the gate and the time of the entry that won.
// 3. A third read is ALREADY_USED again; a forged QR and another night's ticket are INVALID, and that ticket still gets
//    in on its own night.
// 4. Only the gate role reads tickets: cliente gets 403 and no token gets 401.
//
// It reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { buyTickets, call, expect, login, publishEvent } from "./lib/stack.mjs";

const NORTH = "Portão Norte";
const SOUTH = "Portão Sul";
const ANOTHER_EVENT = "Este ingresso é de outro evento.";

const tokens = {
  cliente: await login("cliente"),
  portaria: await login("portaria"),
  organizador: await login("organizador"),
};

// Tonight: the show starts in two hours, like the one a gate checks
const tonight = await publishEvent(tokens.organizador, "Marco 7", {
  startsAt: new Date(Date.now() + 2 * 3_600_000).toISOString(),
});
const anotherNight = await publishEvent(tokens.organizador, "Marco 7 outra noite");
console.log(`eventos ${tonight.id} (hoje) e ${anotherNight.id} (outra noite) publicados`);

const list = await call("GET", "/api/booking/check-ins/events", { token: tokens.portaria });
expect(list.status === 200, `lista da portaria deu ${list.status}`);
const listed = list.body.find((one) => one.eventId === tonight.id);
expect(listed?.title.startsWith("Fumaça do Marco 7"), "o show de hoje na lista da portaria");
console.log(`ok  o show de hoje está na lista da portaria (${list.body.length} evento(s) na lista)`);

const tickets = await buyTickets(tokens.cliente, tonight, ["FULL", "HALF", "FULL", "FULL"]);
const [otherNightTicket] = await buyTickets(tokens.cliente, anotherNight, ["FULL"]);
console.log(`ok  cliente comprou 4 ingressos para hoje e 1 para outra noite`);

await twoGatesAtOnce();
await readAgain();
await notOurs();
await anotherNightsTicket();
await onlyTheGate();
console.log("tudo certo");

// --- Scenarios -------------------------------------------------------------------------------------------------

async function twoGatesAtOnce() {
  for (const ticket of tickets) {
    const [north, south] = await Promise.all([
      checkIn(tonight.id, NORTH, ticket.code),
      checkIn(tonight.id, SOUTH, ticket.code),
    ]);
    const answers = [north, south];
    const valid = answers.filter((one) => one.result === "VALID");
    const used = answers.filter((one) => one.result === "ALREADY_USED");
    expect(
      valid.length === 1 && used.length === 1,
      `um VÁLIDO e um JÁ USADO para ${ticket.ticketId}, vieram ${answers.map((one) => one.result).join(" e ")}`,
    );
    const winnerGate = valid[0] === north ? NORTH : SOUTH;
    expect(
      valid[0].checkedInGate === winnerGate && used[0].checkedInGate === winnerGate,
      `as duas respostas dizem o portão que entrou (${winnerGate})`,
    );
    expect(valid[0].checkedInAt === used[0].checkedInAt, "as duas respostas dizem a mesma hora de entrada");
    expect(
      valid[0].sectorName === ticket.sectorName && valid[0].row === ticket.row && valid[0].number === ticket.number,
      "o VÁLIDO traz o assento do ingresso",
    );
    expect(valid[0].ticketType === ticket.ticketType, `o VÁLIDO diz o tipo do ingresso (${ticket.ticketType})`);
  }
  const mine = (await call("GET", "/api/booking/tickets", { token: tokens.cliente })).body;
  const used = mine.filter((one) => tickets.some((ticket) => ticket.ticketId === one.ticketId));
  expect(
    used.every((one) => one.status === "USED" && one.checkedInAt),
    "os 4 ingressos aparecem como usados em Meus ingressos",
  );
  console.log("ok  dois portões lendo o mesmo QR ao mesmo tempo: 4 de 4 deram um VÁLIDO e um JÁ USADO");
}

async function readAgain() {
  const [ticket] = tickets;
  const first = (await call("GET", "/api/booking/tickets", { token: tokens.cliente })).body.find(
    (one) => one.ticketId === ticket.ticketId,
  );
  const again = await checkIn(tonight.id, "Portão 3", `${ticket.code}\n`);
  expect(again.result === "ALREADY_USED", `a terceira leitura devia dar JÁ USADO, deu ${again.result}`);
  expect(
    [NORTH, SOUTH].includes(again.checkedInGate) && Date.parse(again.checkedInAt) === Date.parse(first.checkedInAt),
    "a terceira leitura diz quando e por onde entrou da primeira vez",
  );
  console.log(`ok  lido de novo: JÁ USADO, entrou pelo ${again.checkedInGate}`);
}

async function notOurs() {
  const [payload, signature] = tickets[0].code.split(".");
  const claims = JSON.parse(Buffer.from(payload, "base64url").toString("utf8"));
  const forged = `${Buffer.from(JSON.stringify({ ...claims, ticketId: crypto.randomUUID() })).toString("base64url")}.${signature}`;
  for (const code of [forged, "https://exemplo.com/ingresso", "isto não é um ingresso"]) {
    const answer = await checkIn(tonight.id, NORTH, code);
    expect(
      answer.result === "INVALID" && answer.ticketId === null && answer.reason,
      `QR falso devia dar INVÁLIDO, deu ${answer.result}`,
    );
  }
  console.log("ok  QR alterado, link e texto qualquer: INVÁLIDO");
}

async function anotherNightsTicket() {
  const tonightAnswer = await checkIn(tonight.id, NORTH, otherNightTicket.code);
  expect(
    tonightAnswer.result === "INVALID" &&
      tonightAnswer.reason === ANOTHER_EVENT &&
      tonightAnswer.eventId === anotherNight.id &&
      tonightAnswer.eventTitle === otherNightTicket.eventTitle,
    `ingresso de outra noite devia dar INVÁLIDO com o evento dele, veio ${JSON.stringify(tonightAnswer)}`,
  );
  const ownNight = await checkIn(anotherNight.id, NORTH, otherNightTicket.code);
  expect(ownNight.result === "VALID", `na noite dele o ingresso devia entrar, deu ${ownNight.result}`);
  console.log("ok  ingresso de outra noite: INVÁLIDO hoje, VÁLIDO na noite dele");
}

async function onlyTheGate() {
  const body = { eventId: tonight.id, gate: NORTH, code: tickets[0].code };
  const customer = await call("POST", "/api/booking/check-ins", { token: tokens.cliente, body });
  expect(customer.status === 403, `cliente lendo ingresso devia dar 403, deu ${customer.status}`);
  const customerList = await call("GET", "/api/booking/check-ins/events", { token: tokens.cliente });
  expect(customerList.status === 403, `cliente vendo a lista da portaria devia dar 403, deu ${customerList.status}`);
  const anonymous = await call("POST", "/api/booking/check-ins", { body });
  expect(anonymous.status === 401, `sem login devia dar 401, deu ${anonymous.status}`);
  const blankGate = await call("POST", "/api/booking/check-ins", {
    token: tokens.portaria,
    body: { ...body, gate: " " },
  });
  expect(
    blankGate.status === 400 && blankGate.body.fields?.gate,
    `portão em branco devia dar 400, deu ${blankGate.status}`,
  );
  console.log("ok  só a portaria lê ingressos (cliente 403, sem login 401) e o portão é obrigatório");
}

// --- Steps -----------------------------------------------------------------------------------------------------

async function checkIn(eventId, gate, code) {
  const response = await call("POST", "/api/booking/check-ins", {
    token: tokens.portaria,
    body: { eventId, gate, code },
  });
  expect(response.status === 200, `conferir deu ${response.status}: ${JSON.stringify(response.body)}`);
  return response.body;
}
