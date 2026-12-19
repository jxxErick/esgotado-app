#!/usr/bin/env node
// Discount coupons on the compose stack (RF30): node scripts/check-coupon.mjs
//
// The organizer creates a coupon with a single use; the customer sees the hold priced with it and places the order,
// which takes that use; once that order is paid, the next order of the event hears that the coupon ran out and nothing
// changes. Giving the use back (an order that expires or whose card is declined) is in OrderFlowIntegrationTest.
//
// It reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { awaitOrder, awaitPayment, call, expect, freeSeats, login, publishEvent } from "./lib/stack.mjs";

const organizer = await login("organizador");
const customer = await login("cliente");
const event = await publishEvent(organizer, "Cupom");
console.log(`evento ${event.id} publicado com ${event.seats.length} assentos`);

const code = await onlyTheOrganizerCreatesTheCoupon();
await theOrderTakesTheOnlyUse(code);
await theNextOrderHearsItRanOut(code);
console.log("tudo certo");

// --- Scenarios -------------------------------------------------------------------------------------------------

/** Typed in lower case with spaces around, as a person might: the booking keeps it in capitals. */
async function onlyTheOrganizerCreatesTheCoupon() {
  const path = `/api/booking/events/${event.id}/coupons`;
  const typed = `fumaca${Date.now().toString(36).slice(-4)}`;
  const coupon = { code: ` ${typed} `, percentOff: 10, maxUses: 1 };

  const asCustomer = await call("POST", path, { token: customer, body: coupon });
  expect(asCustomer.status === 403, `cliente criando cupom deu ${asCustomer.status}`);
  const created = await call("POST", path, { token: organizer, body: coupon });
  expect(created.status === 201, `criar o cupom deu ${created.status}: ${JSON.stringify(created.body)}`);
  const code = typed.toUpperCase();
  expect(
    created.body.code === code && created.body.used === 0,
    `cupom ${code} sem uso, veio ${JSON.stringify(created.body)}`,
  );

  const again = await call("POST", path, { token: organizer, body: { ...coupon, code } });
  expect(again.status === 409, `o mesmo código de novo deu ${again.status}`);
  const tooMuch = await call("POST", path, { token: organizer, body: { ...coupon, code: "OUTRO", percentOff: 95 } });
  expect(tooMuch.status === 400 && tooMuch.body.fields?.percentOff, `desconto de 95% deu ${tooMuch.status}`);
  console.log(`ok  cupom ${code} criado pelo organizador: 403 para o cliente, 409 repetido, 400 acima de 90%`);
  return code;
}

/** A seat of 60 with 10% off: 54,00 plus 5,40 of fee. Asking for the prices takes nothing; the order takes the use. */
async function theOrderTakesTheOnlyUse(code) {
  const [seat] = await freeSeats(event, 1);
  const hold = await holdOne(seat);

  const unknown = await call("GET", `/api/booking/holds/${hold.holdId}?coupon=NAOEXISTE`, { token: customer });
  expect(unknown.status === 422, `cupom que o evento não tem deu ${unknown.status}`);
  const priced = await call("GET", `/api/booking/holds/${hold.holdId}?coupon=${code.toLowerCase()}`, {
    token: customer,
  });
  expect(priced.status === 200 && priced.body.coupon?.code === code, `reserva com o cupom deu ${priced.status}`);
  const full = priced.body.seats[0].options.find((option) => option.type === "FULL");
  expect(
    full.unitPrice === 54 && full.serviceFee === 5.4 && full.total === 59.4,
    `inteira de 60 com 10% deveria dar 54 + 5,40, veio ${JSON.stringify(full)}`,
  );
  expect((await usesTaken(code)) === 0, "ver a reserva com o cupom não gasta uso");

  const placed = await placeWithCoupon(hold, seat, code.toLowerCase());
  expect(placed.status === 201, `fechar o pedido com o cupom deu ${placed.status}: ${JSON.stringify(placed.body)}`);
  const order = placed.body;
  expect(
    order.totalAmount === 59.4 && order.couponCode === code,
    `pedido de 59,40 com o cupom ${code}, veio ${order.totalAmount} com ${order.couponCode}`,
  );
  expect((await usesTaken(code)) === 1, "o pedido gastou o único uso");

  const payment = await awaitPayment(customer, order.orderId, ["AWAITING_PAYMENT"]);
  expect(payment.amount === 59.4, `Pix de 59,40, veio ${payment.amount}`);
  const paid = await call("POST", `/api/psp/charges/${payment.chargeId}/pay`);
  expect(paid.status === 200, `pagar no app do banco deu ${paid.status}`);
  await awaitOrder(customer, order.orderId, ["CONFIRMED"]);
  expect((await usesTaken(code)) === 1, "o pedido pago ficou com o uso");
  console.log("ok  inteira de 60 com o cupom: 54,00 + 5,40 de taxa; pedido de 59,40 pago e o uso gasto");
}

async function theNextOrderHearsItRanOut(code) {
  const [seat] = await freeSeats(event, 1);
  const hold = await holdOne(seat);

  const priced = await call("GET", `/api/booking/holds/${hold.holdId}?coupon=${code}`, { token: customer });
  expect(priced.status === 409, `reserva com o cupom esgotado deu ${priced.status}`);
  const placed = await placeWithCoupon(hold, seat, code);
  expect(placed.status === 409, `pedido com o cupom esgotado deu ${placed.status}`);
  const released = await call("DELETE", `/api/booking/holds/${hold.holdId}`, { token: customer });
  expect(released.status === 204, `soltar a reserva deu ${released.status}`);
  expect((await usesTaken(code)) === 1, "o pedido recusado não mexeu nos usos");
  console.log("ok  com o único uso gasto, a reserva e o pedido seguintes ouvem 409 e nada muda");
}

// --- Steps -----------------------------------------------------------------------------------------------------

async function holdOne(seatId) {
  const hold = await call("POST", "/api/booking/holds", {
    token: customer,
    headers: { "Idempotency-Key": crypto.randomUUID() },
    body: { eventId: event.id, seatIds: [seatId] },
  });
  expect(hold.status === 201, `segurar o assento deu ${hold.status}`);
  return hold.body;
}

function placeWithCoupon(hold, seatId, couponCode) {
  return call("POST", "/api/booking/orders", {
    token: customer,
    body: { holdId: hold.holdId, tickets: [{ seatId, type: "FULL" }], paymentMethod: "PIX", couponCode },
  });
}

async function usesTaken(code) {
  const coupons = await call("GET", `/api/booking/events/${event.id}/coupons`, { token: organizer });
  expect(coupons.status === 200, `listar os cupons deu ${coupons.status}`);
  return coupons.body.find((coupon) => coupon.code === code)?.used;
}
