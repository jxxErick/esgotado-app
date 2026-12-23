#!/usr/bin/env node
// The load test on the compose stack (docs/02-design.md §14; RNF01, RNF02): 5,000 buyers for 500 seats, then the audit.
//
//   node scripts/load-test.mjs postgres          the seat lock in Postgres
//   node scripts/load-test.mjs redis             the seat lock in Redis
//   node scripts/load-test.mjs postgres --fila   the same, with the event's waiting room
//
// BUYERS and SEATS (in rows of 25) change the size. The first run creates the buyers' accounts in Keycloak
// (comprador0001 and on, with DEMO_PASSWORD), which takes a few minutes. The two booking instances run with the
// chosen lock during the test and go back to the one they had. k6 runs in its own container (load-tests/
// sales-opening.js); afterwards this waits for the payments, runs load-tests/audit.sql on booking_db and keeps k6's
// report, the sale's numbers and the audit in load-tests/results/.
//
// It reads DEMO_PASSWORD, KEYCLOAK_ADMIN_PASSWORD and PORT from .env, or from the environment, and never prints
// passwords or tokens.

import { execFileSync, spawn } from "node:child_process";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import os from "node:os";
import { BASE, REAL_MAIL, ROOT, env, expect, health, login, publishEvent, sleep } from "./lib/stack.mjs";

const SEATS_PER_ROW = 25;
const IMPORT_CHUNK = 250;
const IMPORTS_AT_ONCE = 8;
/** With the waiting room, 100 buyers go in every 2 seconds. */
const WAITING_ROOM = { enabled: true, batchSize: 100, intervalSeconds: 2 };
const NO_WAITING_ROOM = { enabled: false, batchSize: 50, intervalSeconds: 10 };
/** The warm-up round, before the one that counts. */
const WARMUP = { buyers: 1000, seats: 100 };
const BOOKING = ["booking-service-1", "booking-service-2"];

const [lock, ...flags] = process.argv.slice(2);
expect(["postgres", "redis"].includes(lock), "uso: node scripts/load-test.mjs postgres|redis [--fila]");
const withWaitingRoom = flags.includes("--fila");
const buyers = Number(env.BUYERS ?? 5000);
const seats = Number(env.SEATS ?? 500);
expect(Number.isInteger(buyers) && buyers >= 1 && buyers <= 9999, "BUYERS vai de 1 a 9999");
expect(seats % SEATS_PER_ROW === 0 && seats >= SEATS_PER_ROW && seats <= 100 * SEATS_PER_ROW,
  `SEATS em fileiras de ${SEATS_PER_ROW}, até ${100 * SEATS_PER_ROW}`);
expect(Boolean(env.KEYCLOAK_ADMIN_PASSWORD), "KEYCLOAK_ADMIN_PASSWORD não está no .env nem no ambiente.");
// Every buyer who gets seats also gets the tickets by e-mail (docs/02-design.md §7.7), and their addresses are made up
expect(!REAL_MAIL, "o MAIL_HOST do .env é um servidor de verdade, e cada compra mandaria um e-mail para um endereço" +
  " inventado. Tire o MAIL_HOST, recrie o booking (docker compose up -d) e rode de novo.");
const scenario = `${lock}${withWaitingRoom ? "-fila" : ""}`;
const startedAt = new Date();

console.log(`Prova de carga: ${buyers} compradores, ${seats} assentos, trava ${lock}` +
  `${withWaitingRoom ? ", com fila virtual" : ""}.`);
for (const service of [...BOOKING, "gateway", "keycloak"]) {
  expect(health(service) === "healthy", `${service} não está no ar: docker compose up -d`);
}

await createBuyers();
const lockBefore = currentLock();
if (lockBefore !== lock) {
  restoreLockOnExit(lockBefore);
  useLock(lock);
}
// A booking just started runs its hot paths in the JVM's interpreter for a while, and a real sale opens on a stack
// that has been up for hours: a shorter round goes first, and its numbers are not kept
const organizer = await login("organizador");
const warmupSize = { buyers: Math.min(WARMUP.buyers, buyers), seats: Math.min(WARMUP.seats, seats) };
const warmup = await saleEvent(organizer, "Aquecimento", warmupSize);
console.log(`  Aquecimento: ${warmupSize.buyers} compradores para ${warmupSize.seats} assentos, números descartados...`);
await runK6(warmup, { ...warmupSize, quiet: true });

const event = await saleEvent(organizer, "Abertura de vendas", { buyers, seats });
console.log(`  Evento ${event} publicado; o k6 abre as vendas.`);
const k6 = await runK6(event, { buyers, seats, quiet: false });
await paymentsSettled(event);
const problems = audit();
report(event, k6, saleNumbers(event), problems);
expect(problems.length === 0, "a auditoria achou problemas");
// k6 ends with 99 when a threshold fails; anything else means the test itself did not run to the end
expect(k6.code !== 99, "o k6 terminou, mas algum limite (threshold) não passou");
expect(k6.code === 0, `o k6 não terminou direito (código ${k6.code})`);
console.log("tudo certo");

/** An event with the seats in rows of 25, behind the waiting room when the run has one; returns its id. */
async function saleEvent(organizer, label, size) {
  const event = await publishEvent(organizer, label, {
    rowCount: size.seats / SEATS_PER_ROW,
    seatsPerRow: SEATS_PER_ROW,
    venueName: "Arena da Prova de Carga",
    title: `${label}: ${size.buyers} compradores para ${size.seats} assentos`,
    waitingRoom: withWaitingRoom ? WAITING_ROOM : NO_WAITING_ROOM,
  });
  expect(/^[0-9a-f-]{36}$/.test(event.id), `evento com id estranho: ${event.id}`);
  return event.id;
}

/** The buyers' accounts, comprador0001 and on, created once: Keycloak hashes each password, so it goes in parallel. */
async function createBuyers() {
  const existing = Number(await admin("GET", "/admin/realms/soldout/users/count?username=comprador"));
  if (existing >= buyers) {
    return;
  }
  console.log(`  Criando as contas dos compradores no Keycloak (${existing} de ${buyers} já existem)...`);
  const chunks = [];
  for (let first = 1; first <= buyers; first += IMPORT_CHUNK) {
    chunks.push(Array.from({ length: Math.min(IMPORT_CHUNK, buyers - first + 1) }, (_, index) => first + index));
  }
  let done = 0;
  const importNext = async () => {
    for (let chunk = chunks.shift(); chunk; chunk = chunks.shift()) {
      await admin("POST", "/admin/realms/soldout/partialImport", {
        ifResourceExists: "SKIP",
        users: chunk.map(buyerAccount),
      });
      done += chunk.length;
      console.log(`    ${done} de ${buyers}`);
    }
  };
  await Promise.all(Array.from({ length: IMPORTS_AT_ONCE }, importNext));
}

function buyerAccount(number) {
  const username = `comprador${String(number).padStart(4, "0")}`;
  return {
    username,
    email: `${username}@example.com`,
    firstName: "Comprador",
    lastName: String(number).padStart(4, "0"),
    enabled: true,
    emailVerified: true,
    credentials: [{ type: "password", value: env.DEMO_PASSWORD, temporary: false }],
    realmRoles: ["default-roles-soldout"],
  };
}

/** A call to Keycloak's admin API, with a fresh token each time: the master realm's tokens last one minute. */
async function admin(method, path, body) {
  const token = await fetch(`${BASE}/auth/realms/master/protocol/openid-connect/token`, {
    method: "POST",
    body: new URLSearchParams({
      client_id: "admin-cli",
      grant_type: "password",
      username: "admin",
      password: env.KEYCLOAK_ADMIN_PASSWORD,
    }),
  });
  expect(token.ok, `o admin do Keycloak não entrou (${token.status})`);
  const response = await fetch(`${BASE}/auth${path}`, {
    method,
    headers: {
      Authorization: `Bearer ${(await token.json()).access_token}`,
      ...(body ? { "Content-Type": "application/json" } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  expect(response.ok, `${method} ${path} no Keycloak deu ${response.status}`);
  return response.json();
}

function currentLock() {
  return execFileSync("docker", ["compose", "exec", "-T", BOOKING[0], "printenv", "SEAT_LOCK"], {
    cwd: ROOT,
    encoding: "utf8",
  }).trim();
}

/** Recreates both booking instances with the lock and waits until they are healthy again. */
function useLock(seatLock) {
  console.log(`  Booking com a trava ${seatLock}: recriando as duas instâncias...`);
  execFileSync("docker", ["compose", "up", "-d", "--no-deps", "--wait", "--wait-timeout", "300", ...BOOKING], {
    cwd: ROOT,
    env: { ...process.env, SEAT_LOCK: seatLock },
    stdio: "ignore",
  });
  expect(currentLock() === seatLock, `o booking não ficou com a trava ${seatLock}`);
}

/** Booking goes back to its own lock however this ends: done, failed or stopped with Ctrl-C. */
function restoreLockOnExit(seatLock) {
  process.on("SIGINT", () => process.exit(130));
  process.on("exit", () => {
    try {
      useLock(seatLock);
    } catch {
      console.error(`    não consegui voltar o booking para a trava ${seatLock}: SEAT_LOCK=${seatLock} docker compose up -d`);
    }
  });
}

/** k6 in its container; its report shows up here as it ends (unless quiet) and comes back for the results file. */
function runK6(eventId, { buyers: count, seats: seatCount, quiet }) {
  const args = ["compose", "run", "--rm", "--no-deps", "k6", "run", "--no-color", "--quiet",
    "-e", `EVENT_ID=${eventId}`, "-e", `BUYERS=${count}`, "-e", `SEATS=${seatCount}`,
    "-e", `WAITING_ROOM=${withWaitingRoom ? 1 : 0}`, "/load-tests/sales-opening.js"];
  const opening = Math.ceil(count / 25) + 20;
  console.log(`    Os compradores entram no site ao longo de ${opening - 20} s; as vendas abrem em ${opening} s.`);
  const started = Date.now();
  const heartbeat = setInterval(() => console.log(`    k6 rodando há ${Math.round((Date.now() - started) / 1000)} s`), 30_000);
  return new Promise((resolve) => {
    const child = spawn("docker", args, { cwd: ROOT, stdio: ["ignore", "pipe", quiet ? "ignore" : "inherit"] });
    let output = "";
    child.stdout.on("data", (chunk) => {
      output += chunk;
      if (!quiet) {
        process.stdout.write(chunk);
      }
    });
    child.on("close", (code) => {
      clearInterval(heartbeat);
      resolve({ code, output });
    });
  });
}

/**
 * Every order of the event out of PENDING_PAYMENT: the buyers wait for theirs, this waits for the stragglers. The
 * audit holds in the middle of a sale too, so after two minutes it goes on and says how many are still waiting.
 */
async function paymentsSettled(eventId) {
  const deadline = Date.now() + 120_000;
  let pending;
  do {
    pending = Number(sql(`select count(*) from customer_order where event_id = '${eventId}' and status = 'PENDING_PAYMENT'`));
    if (pending > 0) {
      await sleep(2_000);
    }
  } while (pending > 0 && Date.now() < deadline);
  if (pending > 0) {
    console.log(`  Ainda há ${pending} pedido(s) esperando o pagamento; a auditoria vale assim mesmo.`);
  }
}

function saleNumbers(eventId) {
  const [sold, held, free, tickets, paidOrders, holds] = sql(`
    select (select count(*) from event_seat where event_id = '${eventId}' and status = 'SOLD'),
           (select count(*) from event_seat where event_id = '${eventId}' and status = 'HELD'),
           (select count(*) from event_seat where event_id = '${eventId}' and status = 'AVAILABLE'),
           (select count(*) from ticket where event_id = '${eventId}'),
           (select count(*) from customer_order where event_id = '${eventId}' and status = 'CONFIRMED'),
           (select count(*) from hold where event_id = '${eventId}')`)
    .trim()
    .split("|")
    .map(Number);
  return { sold, held, free, tickets, paidOrders, holds };
}

/** load-tests/audit.sql on the whole booking_db: one line per problem, none when no seat went to two buyers. */
function audit() {
  return sql(readFileSync(`${ROOT}load-tests/audit.sql`, "utf8"))
    .split("\n")
    .filter((line) => line.trim());
}

function sql(query) {
  return execFileSync(
    "docker",
    ["compose", "exec", "-T", "postgres", "psql", "-X", "-q", "-A", "-t", "-F", "|", "-v", "ON_ERROR_STOP=1",
      "-U", "booking", "-d", "booking_db", "-f", "-"],
    { cwd: ROOT, input: query, encoding: "utf8" },
  );
}

function report(eventId, k6, sale, problems) {
  const verdict = problems.length === 0 ? "nenhum problema em todo o banco do booking" : `${problems.length} problema(s)`;
  const text = [
    `Prova de carga do Esgotado: ${scenario}`,
    `${startedAt.toISOString()} | ${buyers} compradores | ${seats} assentos | trava ${lock} | ` +
      `fila virtual ${withWaitingRoom ? `de ${WAITING_ROOM.batchSize} a cada ${WAITING_ROOM.intervalSeconds} s` : "desligada"}`,
    `Máquina: ${os.cpus()[0].model.trim()}, ${Math.round(os.totalmem() / 2 ** 30)} GB; ${dockerMachine()}`,
    `Evento: ${eventId}`,
    "",
    k6.output.trim(),
    "",
    `Venda: ${sale.sold} assentos vendidos, ${sale.held} segurados, ${sale.free} livres; ${sale.tickets} ingressos; ` +
      `${sale.paidOrders} pedidos pagos de ${sale.holds} reservas`,
    `Auditoria (load-tests/audit.sql): ${verdict}`,
    ...problems.map((line) => `  ${line}`),
  ].join("\n");
  mkdirSync(`${ROOT}load-tests/results`, { recursive: true });
  const file = `load-tests/results/${scenario}.txt`;
  writeFileSync(`${ROOT}${file}`, `${text}\n`);
  console.log(`\n${text.split("\n").slice(-2 - problems.length).join("\n")}`);
  console.log(`Relatório em ${file}`);
}

function dockerMachine() {
  const [cpus, memory] = execFileSync("docker", ["info", "--format", "{{.NCPU}} {{.MemTotal}}"], { encoding: "utf8" })
    .trim()
    .split(" ")
    .map(Number);
  return `Docker com ${cpus} CPUs e ${(memory / 2 ** 30).toFixed(1)} GB para a stack inteira e o k6`;
}
