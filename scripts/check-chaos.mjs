#!/usr/bin/env node
// The bank in chaos mode on the compose stack (T8.2, RNF04): node scripts/check-chaos.mjs
//
// As admin, it turns each kind of chaos on through the gateway and checks that the sales go on: a bank slower than
// payment's timeout, a bank that fails every call until the circuit breaker opens, a flaky bank, webhooks that come
// twice and cards that are all declined. With booking started with HOLD_DURATION=2m it also checks that a webhook that
// arrives after the order's deadline turns into a refund; a shorter hold leaves no time for the circuit breaker to
// close again. The bank is calm again at the end, even when a check fails.
//
// It reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { execFileSync } from "node:child_process";
import {
  BASE,
  awaitOrder,
  awaitPayment,
  call,
  expect,
  expectSeats,
  freeSeats,
  login,
  logs,
  placeOrder,
  publishEvent,
  untilPastDue,
  waitFor,
} from "./lib/stack.mjs";

const SHORT_WINDOW_MS = 2 * 60_000;
/** Enough for the bank to come back, the circuit breaker to close and the retry job to charge again. */
const SHORTEST_WINDOW_MS = 90_000;
/** Above payment's read timeout (3 s): every call gives up before the bank answers. */
const SLOWER_THAN_THE_TIMEOUT_MS = 3_500;
const CALM = { latencyMs: 0, errorRate: 0, duplicateWebhooks: false, webhookDelaySeconds: 0, cardDeclineRate: 0 };

const admin = await login("organizador");
const customer = await login("cliente");
let chaosOn = false;
calmOnExit();

await onlyAnAdminTouchesTheChaos();
const event = await publishEvent(admin, "Marco 8", { rowCount: 2, seatsPerRow: 6 });
console.log(`evento ${event.id} publicado com ${event.seats.length} assentos`);

const window = await aSlowBankStillCharges();
const circuitSince = await aBankThatIsDownOpensTheCircuit();
await aFlakyBankStillSells();
await webhooksThatComeTwiceApplyOnce();
await declinedCardsGiveTheSeatBack();
if (window <= SHORT_WINDOW_MS) {
  await aWebhookPastTheDeadlineBecomesARefund();
} else {
  console.log(
    `--  webhook atrasado pulado: o pedido vence em ${Math.round(window / 60_000)} min.` +
      " Suba o booking com HOLD_DURATION=2m para ver o estorno.",
  );
}

await chaos(CALM);
const final = await call("GET", "/api/psp/chaos", { token: admin });
expect(final.status === 200 && final.body.active === false, "o banco ficou calmo no fim");
await waitFor("o circuito do banco fechar de novo", () => logs("payment-service", circuitSince).includes("to CLOSED"));
console.log("ok  banco calmo de novo e circuito fechado");
console.log("tudo certo");

// --- Scenarios -------------------------------------------------------------------------------------------------

async function onlyAnAdminTouchesTheChaos() {
  expect((await call("GET", "/api/psp/chaos")).status === 401, "sem login, o caos responde 401");
  const asCustomer = await call("PUT", "/api/psp/chaos", { token: customer, body: CALM });
  expect(asCustomer.status === 403, `cliente mexendo no caos deu ${asCustomer.status}`);
  const tooMuch = await call("PUT", "/api/psp/chaos", { token: admin, body: { ...CALM, errorRate: 1.5 } });
  expect(tooMuch.status === 400 && tooMuch.body.fields?.errorRate, `falhas acima de 100% deu ${tooMuch.status}`);
  const current = await call("GET", "/api/psp/chaos", { token: admin });
  expect(current.status === 200, `ler o caos como admin deu ${current.status}`);
  console.log("ok  só o admin mexe no caos: 401 sem login, 403 para o cliente, 400 para falhas acima de 100%");
}

/**
 * Every call to the bank takes longer than payment waits. The call that gave up still created the charge at the bank,
 * and the retry, once the bank is quick again, gets that same charge back: same Idempotency-Key, one charge.
 */
async function aSlowBankStillCharges() {
  const since = logMark();
  await chaos({ ...CALM, latencyMs: SLOWER_THAN_THE_TIMEOUT_MS });
  const [seat] = await freeSeats(event, 1);
  const order = await placeOrder(customer, event, [ticket(seat, "FULL")], "PIX");
  const window = Date.parse(order.expiresAt) - Date.parse(order.createdAt);
  expect(
    window >= SHORTEST_WINDOW_MS,
    `o pedido vence em ${Math.round(window / 1000)} s, pouco para o banco voltar; use HOLD_DURATION=2m ou mais`,
  );
  await waitFor(
    "o pagamento desistir do banco lento",
    () => logs("payment-service", since).includes(`Charge for order ${order.orderId} failed`),
    60_000,
  );
  const quickAgainAt = Date.now();
  await chaos(CALM);

  const payment = await awaitPayment(customer, order.orderId, ["AWAITING_PAYMENT"], 90_000);
  const charge = (await call("GET", `/api/psp/charges/${payment.chargeId}`)).body;
  expect(
    Date.parse(charge.createdAt) < quickAgainAt,
    "a cobrança é a que o banco lento criou na chamada que estourou o tempo",
  );
  await payInTheBankApp(payment.chargeId);
  await awaitOrder(customer, order.orderId, ["CONFIRMED"]);
  console.log(
    "ok  banco lento: o pagamento desistiu em 3 s, tentou de novo e ficou com a cobrança que o banco já tinha",
  );
  return window;
}

/** A bank that fails every call opens payment's circuit breaker; when the bank comes back, the sale goes through. */
async function aBankThatIsDownOpensTheCircuit() {
  const since = logMark();
  await chaos({ ...CALM, errorRate: 1 });
  const [seat] = await freeSeats(event, 1);
  const order = await placeOrder(customer, event, [ticket(seat, "FULL")], "PIX");
  await waitFor("o circuit breaker abrir", () => logs("payment-service", since).includes("to OPEN"), 60_000);
  await chaos(CALM);

  const payment = await awaitPayment(customer, order.orderId, ["AWAITING_PAYMENT"], 120_000);
  await payInTheBankApp(payment.chargeId);
  await awaitOrder(customer, order.orderId, ["CONFIRMED"]);
  console.log("ok  banco fora do ar: o circuit breaker abriu, e o job cobrou quando o banco voltou");
  return since;
}

/** 30% of the calls fail: payment's retries absorb them and every card sale ends confirmed. */
async function aFlakyBankStillSells() {
  await chaos({ ...CALM, errorRate: 0.3 });
  for (let sale = 1; sale <= 3; sale++) {
    const [seat] = await freeSeats(event, 1);
    const order = await placeOrder(customer, event, [ticket(seat, "FULL")], "CARD");
    await awaitOrder(customer, order.orderId, ["CONFIRMED"], 120_000);
    await expectSeats(event, [seat], "SOLD");
  }
  await chaos(CALM);
  console.log("ok  banco instável (30% de falhas): 3 vendas no cartão, as 3 confirmadas");
}

/** Every webhook comes twice: payment applies it once and booking issues the tickets once. */
async function webhooksThatComeTwiceApplyOnce() {
  await chaos({ ...CALM, duplicateWebhooks: true });
  const seats = await freeSeats(event, 2);
  const order = await placeOrder(
    customer,
    event,
    seats.map((seat) => ticket(seat, "FULL")),
    "CARD",
  );
  await awaitOrder(customer, order.orderId, ["CONFIRMED"]);
  await chaos(CALM);

  const payment = await awaitPayment(customer, order.orderId, ["APPROVED"]);
  const tickets = (await call("GET", "/api/booking/tickets", { token: customer })).body.filter(
    (one) => one.orderId === order.orderId,
  );
  expect(tickets.length === 2, `2 ingressos para 2 assentos, vieram ${tickets.length}`);
  console.log(`ok  webhook em dobro: pagamento ${payment.status} uma vez, 2 ingressos para 2 assentos`);
}

/** The bank declines every card: the order is cancelled and the seat goes back on sale. */
async function declinedCardsGiveTheSeatBack() {
  await chaos({ ...CALM, cardDeclineRate: 1 });
  const [seat] = await freeSeats(event, 1);
  const order = await placeOrder(customer, event, [ticket(seat, "FULL")], "CARD");
  await awaitOrder(customer, order.orderId, ["CANCELLED"]);
  await expectSeats(event, [seat], "AVAILABLE");
  await chaos(CALM);
  console.log("ok  cartão recusado: pedido CANCELLED e o assento de volta à venda");
}

/**
 * The customer pays in time, but the bank's webhook leaves only after the order's deadline: the order expires
 * meanwhile, and the money that arrives late goes back as a refund (docs/02-design.md §7.2).
 */
async function aWebhookPastTheDeadlineBecomesARefund() {
  const [seat] = await freeSeats(event, 1);
  const order = await placeOrder(customer, event, [ticket(seat, "FULL")], "PIX");
  const payment = await awaitPayment(customer, order.orderId, ["AWAITING_PAYMENT"]);

  // Past the deadline and the expiration job's round; only this payment's webhook waits that long
  const delaySeconds = Math.ceil((untilPastDue(order) - 5_000) / 1000);
  await chaos({ ...CALM, webhookDelaySeconds: delaySeconds });
  await payInTheBankApp(payment.chargeId);
  await chaos(CALM);

  await awaitOrder(customer, order.orderId, ["EXPIRED"], untilPastDue(order));
  await awaitOrder(customer, order.orderId, ["REFUNDED"], (delaySeconds + 90) * 1000);
  const charge = await call("GET", `/api/psp/charges/${payment.chargeId}`);
  expect(charge.body.status === "REFUNDED", `cobrança estornada no banco, está ${charge.body.status}`);
  console.log(`ok  webhook ${delaySeconds} s atrasado: pedido EXPIRED, depois o estorno, pedido REFUNDED`);
}

// --- Steps -----------------------------------------------------------------------------------------------------

async function chaos(settings) {
  const changed = await call("PUT", "/api/psp/chaos", { token: admin, body: settings });
  expect(changed.status === 200, `mudar o caos deu ${changed.status}: ${JSON.stringify(changed.body)}`);
  chaosOn = changed.body.active;
}

async function payInTheBankApp(chargeId) {
  const paid = await call("POST", `/api/psp/charges/${chargeId}/pay`);
  expect(paid.status === 200, `pagar no app do banco deu ${paid.status}`);
}

function ticket(seatId, type) {
  return { seatId, type };
}

/** A few seconds back, so the container's clock running a little behind loses nothing. */
function logMark() {
  return new Date(Date.now() - 5_000).toISOString();
}

/**
 * The chaos never outlives the script. A failed check ends in process.exit(), and an exit handler can only work
 * synchronously, so a short child process puts the bank back to calm.
 */
function calmOnExit() {
  process.on("SIGINT", () => process.exit(130));
  process.on("exit", () => {
    if (!chaosOn) {
      return;
    }
    const putCalm =
      "fetch(process.env.CHAOS_URL, { method: 'PUT', headers: { Authorization: 'Bearer ' + process.env.CHAOS_TOKEN," +
      " 'Content-Type': 'application/json' }, body: process.env.CHAOS_BODY })" +
      ".then((response) => process.exit(response.ok ? 0 : 1), () => process.exit(1))";
    try {
      execFileSync(process.execPath, ["-e", putCalm], {
        env: {
          ...process.env,
          CHAOS_URL: `${BASE}/api/psp/chaos`,
          CHAOS_TOKEN: admin,
          CHAOS_BODY: JSON.stringify(CALM),
        },
        stdio: "ignore",
        timeout: 10_000,
      });
      console.error("    o banco voltou a ficar calmo");
    } catch {
      console.error("    não consegui desligar o caos: desligue em /admin/caos");
    }
  });
}
