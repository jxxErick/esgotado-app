#!/usr/bin/env node
// Smoke test of a whole purchase on the compose stack (T3.8): node scripts/smoke-purchase.mjs
//
// Always: a Pix paid in time gives signed tickets, and a card gets its answer from the bank by itself.
// With booking started with HOLD_DURATION=30s it also checks that an unpaid order expires and gives its seat back,
// and that a payment the bank took while payment-service was down comes back as a refund. That last part stops
// and starts the payment-service container.
//
// It reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { call, compose, expect, login, publishEvent, waitFor } from "./lib/stack.mjs";

const SHORT_WINDOW_MS = 2 * 60_000;

const organizer = await login("organizador");
const customer = await login("cliente");
const event = await publishEvent(organizer, "Marco 3");
console.log(`evento ${event.id} publicado com ${event.seats.length} assentos`);

const window = await pixPaidInTime();
await cardAnsweredByTheBank();
if (window <= SHORT_WINDOW_MS) {
  await unpaidOrderExpires();
  await latePaymentIsRefunded();
} else {
  console.log(
    `--  vencimento e estorno pulados: o pedido vence em ${Math.round(window / 60_000)} min.` +
      " Suba o booking com HOLD_DURATION=30s para ver os dois.",
  );
}
console.log("tudo certo");

// --- Scenarios -------------------------------------------------------------------------------------------------

/** Holds two seats, pays the Pix in the "bank app" and gets two signed tickets. Returns the time to pay. */
async function pixPaidInTime() {
  const [full, half] = await freeSeats(2);
  const order = await placeOrder([ticket(full, "FULL"), ticket(half, "HALF")], "PIX");
  expect(order.totalAmount === 99, `total de 99,00 (60 + meia 30 + 10% de taxa), veio ${order.totalAmount}`);

  const payment = await awaitPayment(order.orderId, ["AWAITING_PAYMENT"]);
  expect(validBrCode(payment.pixCopyPaste), "Pix copia e cola no padrão BR Code, com o CRC certo");
  const charge = await call("GET", `/api/psp/charges/${payment.chargeId}`);
  expect(charge.status === 200 && charge.body.status === "PENDING", "cobrança aberta no banco");

  const paid = await call("POST", `/api/psp/charges/${payment.chargeId}/pay`);
  expect(paid.status === 200, `pagar no app do banco deu ${paid.status}`);
  await awaitOrder(order.orderId, ["CONFIRMED"]);

  const tickets = (await call("GET", "/api/booking/tickets", { token: customer })).body.filter(
    (one) => one.orderId === order.orderId,
  );
  expect(tickets.length === 2, `2 ingressos do pedido, vieram ${tickets.length}`);
  for (const one of tickets) {
    const claims = JSON.parse(Buffer.from(one.code.split(".")[0], "base64url").toString("utf8"));
    expect(claims.ticketId === one.ticketId && claims.eventId === event.id, "QR do ingresso aponta para ele");
  }
  await expectSeats([full, half], "SOLD");
  console.log(`ok  Pix pago a tempo: pedido CONFIRMED, 2 ingressos com QR assinado, assentos SOLD`);
  return Date.parse(order.expiresAt) - Date.parse(order.createdAt);
}

/** The bank answers a card alone in about a second: approved gives tickets, declined gives the seat back. */
async function cardAnsweredByTheBank() {
  const [seat] = await freeSeats(1);
  const order = await placeOrder([ticket(seat, "FULL")], "CARD");
  const status = await awaitOrder(order.orderId, ["CONFIRMED", "CANCELLED"]);
  await expectSeats([seat], status === "CONFIRMED" ? "SOLD" : "AVAILABLE");
  console.log(`ok  cartão respondido pelo banco: pedido ${status}`);
}

/** Nobody pays: the order expires with its hold, the seat goes back and the charge closes at the bank. */
async function unpaidOrderExpires() {
  const [seat] = await freeSeats(1);
  const order = await placeOrder([ticket(seat, "FULL")], "PIX");
  const payment = await awaitPayment(order.orderId, ["AWAITING_PAYMENT"]);

  await awaitOrder(order.orderId, ["EXPIRED"], untilPastDue(order));
  await expectSeats([seat], "AVAILABLE");
  const closed = await awaitPayment(order.orderId, ["CANCELLED", "EXPIRED"]);
  const charge = await waitFor("a cobrança fechar no banco", async () => {
    const found = await call("GET", `/api/psp/charges/${payment.chargeId}`);
    return ["CANCELLED", "EXPIRED"].includes(found.body.status) ? found.body.status : null;
  });
  console.log(`ok  pedido sem pagamento: EXPIRED, assento de volta, pagamento ${closed.status}, cobrança ${charge}`);
}

/**
 * The customer pays in time, but payment-service is down: the bank keeps the webhook, the order expires in
 * booking meanwhile, and once payment-service is back the money that arrived late goes back by itself.
 */
async function latePaymentIsRefunded() {
  const [seat] = await freeSeats(1);
  const order = await placeOrder([ticket(seat, "FULL")], "PIX");
  const payment = await awaitPayment(order.orderId, ["AWAITING_PAYMENT"]);

  compose("stop", "payment-service");
  try {
    const paid = await call("POST", `/api/psp/charges/${payment.chargeId}/pay`);
    expect(paid.status === 200, `pagar no app do banco deu ${paid.status}`);
    await awaitOrder(order.orderId, ["EXPIRED"], untilPastDue(order));
  } finally {
    compose("start", "payment-service");
  }

  await awaitOrder(order.orderId, ["REFUNDED"], 4 * 60_000);
  const charge = await call("GET", `/api/psp/charges/${payment.chargeId}`);
  expect(charge.body.status === "REFUNDED", `cobrança estornada no banco, está ${charge.body.status}`);
  await awaitPayment(order.orderId, ["REFUNDED"]);
  console.log("ok  pago atrasado: pedido EXPIRED, estorno no banco, pedido REFUNDED");
}

// --- Steps -----------------------------------------------------------------------------------------------------

async function freeSeats(count) {
  const map = (await call("GET", `/api/booking/events/${event.id}/seats`)).body;
  const free = map.sectors.flatMap((sector) => sector.seats).filter((seat) => seat.status === "AVAILABLE");
  expect(free.length >= count, `${count} assento(s) livre(s), há ${free.length}`);
  return free.slice(0, count).map((seat) => seat.seatId);
}

async function placeOrder(tickets, paymentMethod) {
  const hold = await call("POST", "/api/booking/holds", {
    token: customer,
    headers: { "Idempotency-Key": crypto.randomUUID() },
    body: { eventId: event.id, seatIds: tickets.map((one) => one.seatId) },
  });
  expect(hold.status === 201, `segurar assentos deu ${hold.status}`);
  const order = await call("POST", "/api/booking/orders", {
    token: customer,
    body: { holdId: hold.body.holdId, tickets, paymentMethod },
  });
  expect(order.status === 201, `fechar o pedido deu ${order.status}: ${JSON.stringify(order.body)}`);
  return order.body;
}

function ticket(seatId, type) {
  return { seatId, type };
}

/** Waits for the order to reach one of the statuses and returns the one it reached. */
async function awaitOrder(orderId, statuses, timeout) {
  return waitFor(
    `o pedido ficar ${statuses.join(" ou ")}`,
    async () => {
      const order = await call("GET", `/api/booking/orders/${orderId}`, { token: customer });
      return statuses.includes(order.body?.status) ? order.body.status : null;
    },
    timeout,
  );
}

/** Waits for the payment to exist and reach one of the statuses, and returns it. */
async function awaitPayment(orderId, statuses) {
  return waitFor(`o pagamento ficar ${statuses.join(" ou ")}`, async () => {
    const payment = await call("GET", `/api/payments/orders/${orderId}`, { token: customer });
    return payment.status === 200 && statuses.includes(payment.body.status) ? payment.body : null;
  });
}

async function expectSeats(seatIds, status) {
  await waitFor(`os assentos ficarem ${status}`, async () => {
    const map = (await call("GET", `/api/booking/events/${event.id}/seats`)).body;
    const seats = map.sectors.flatMap((sector) => sector.seats).filter((seat) => seatIds.includes(seat.seatId));
    return seats.every((seat) => seat.status === status);
  });
}

/** Past the order's deadline, plus the expiration job's round and some slack. */
function untilPastDue(order) {
  return Math.max(Date.parse(order.expiresAt) - Date.now(), 0) + 30_000;
}

// --- Plumbing --------------------------------------------------------------------------------------------------

/** EMV CRC16-CCITT-FALSE over everything up to and including "6304", as the Pix BR Code asks. */
function validBrCode(code) {
  if (!code?.startsWith("000201") || !code.includes("br.gov.bcb.pix")) {
    return false;
  }
  let crc = 0xffff;
  for (const byte of Buffer.from(code.slice(0, -4), "utf8")) {
    crc ^= byte << 8;
    for (let bit = 0; bit < 8; bit++) {
      crc = crc & 0x8000 ? ((crc << 1) ^ 0x1021) & 0xffff : (crc << 1) & 0xffff;
    }
  }
  return crc.toString(16).toUpperCase().padStart(4, "0") === code.slice(-4);
}
