// What the scripts share: the compose stack's address, logins, calls through the gateway and patience.
// Reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

export const ROOT = fileURLToPath(new URL("../..", import.meta.url));
export const env = { ...readDotEnv(`${ROOT}.env`), ...process.env };
export const BASE = env.BASE_URL ?? `http://localhost:${env.PORT ?? 8040}`;
/** Mailpit, the inbox where the stack's e-mails land. */
export const INBOX = env.INBOX_URL ?? `http://localhost:${env.MAILPIT_PORT ?? 8041}`;
/** The .env names a mail server of its own: the e-mails leave this PC instead of landing in the inbox. */
export const REAL_MAIL = Boolean(env.MAIL_HOST) && env.MAIL_HOST !== "mailpit";

if (!env.DEMO_PASSWORD) {
  fail("DEMO_PASSWORD não está no .env nem no ambiente.");
}

/** A Keycloak token for a demo user, through the soldout-cli client. */
export async function login(username) {
  const response = await fetch(`${BASE}/auth/realms/soldout/protocol/openid-connect/token`, {
    method: "POST",
    body: new URLSearchParams({
      client_id: "soldout-cli",
      grant_type: "password",
      username,
      password: env.DEMO_PASSWORD,
    }),
  });
  if (!response.ok) {
    fail(`não consegui entrar como ${username} (${response.status}). A stack está no ar em ${BASE}?`);
  }
  return (await response.json()).access_token;
}

/** A call to Keycloak's admin API, with a fresh token each time: the master realm's tokens last one minute. */
export async function keycloakAdmin(method, path, body) {
  expect(Boolean(env.KEYCLOAK_ADMIN_PASSWORD), "KEYCLOAK_ADMIN_PASSWORD não está no .env nem no ambiente.");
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
  const text = await response.text();
  return text ? JSON.parse(text) : null;
}

/**
 * Creates a venue with one sector, an event on it, prices it and publishes it; waits for booking to see it. Unless told
 * otherwise, it is a show in Natal, in 30 days at 23:00 UTC, costs 60, has no waiting room and is named after the label.
 */
export async function publishEvent(
  organizer,
  label,
  {
    rowCount = 2,
    seatsPerRow = 5,
    waitingRoom = { enabled: false, batchSize: 50, intervalSeconds: 10 },
    startsAt = new Date(Date.now() + 30 * 86_400_000).toISOString().slice(0, 11) + "23:00:00Z",
    tag = Date.now().toString(36),
    venueName = `Sala Fumaça ${tag}`,
    title = `Fumaça do ${label} ${tag}`,
    description,
    city = "Natal",
    category = "SHOW",
    price = 60.0,
  } = {},
) {
  const venue = await created(organizer, "/api/catalog/venues", {
    name: venueName,
    city,
    address: "Rua Chile, 3",
    sectors: [{ name: "Plateia", rowCount, seatsPerRow }],
  });
  const draft = await created(organizer, "/api/catalog/events", {
    venueId: venue.id,
    title,
    description,
    category,
    startsAt,
    maxSeatsPerOrder: 4,
    waitingRoom,
  });
  const priced = await call("PUT", `/api/catalog/events/${draft.id}/prices`, {
    token: organizer,
    body: { prices: [{ sectorId: venue.sectors[0].id, price }] },
  });
  expect(priced.status === 200, `preço do setor deu ${priced.status}`);
  const published = await call("POST", `/api/catalog/events/${draft.id}/publish`, { token: organizer });
  expect(published.status === 200, `publicar deu ${published.status}`);
  const map = await waitFor("o booking receber o evento", async () => {
    const found = await call("GET", `/api/booking/events/${draft.id}/seats`);
    return found.status === 200 ? found.body : null;
  });
  return { id: draft.id, seats: map.sectors.flatMap((sector) => sector.seats) };
}

/**
 * Buys tickets for the customer: holds the first free seats, pays the Pix in the simulated bank app and waits for the
 * order to be confirmed. One ticket per type given, in that order; returns the tickets.
 */
export async function buyTickets(customer, event, types) {
  const map = (await call("GET", `/api/booking/events/${event.id}/seats`)).body;
  const free = map.sectors
    .flatMap((sector) => sector.seats.map((seat) => ({ ...seat, sectorName: sector.name })))
    .filter((seat) => seat.status === "AVAILABLE");
  expect(free.length >= types.length, `${types.length} assento(s) livre(s), há ${free.length}`);
  const seats = free.slice(0, types.length);
  const tickets = types.map((type, index) => ({ seatId: seats[index].seatId, type }));

  const hold = await call("POST", "/api/booking/holds", {
    token: customer,
    headers: { "Idempotency-Key": crypto.randomUUID() },
    body: { eventId: event.id, seatIds: tickets.map((one) => one.seatId) },
  });
  expect(hold.status === 201, `segurar assentos deu ${hold.status}`);
  const order = await call("POST", "/api/booking/orders", {
    token: customer,
    body: { holdId: hold.body.holdId, tickets, paymentMethod: "PIX" },
  });
  expect(order.status === 201, `fechar o pedido deu ${order.status}: ${JSON.stringify(order.body)}`);
  const orderId = order.body.orderId;

  const payment = await waitFor("a cobrança do Pix", async () => {
    const found = await call("GET", `/api/payments/orders/${orderId}`, { token: customer });
    return found.status === 200 && found.body.status === "AWAITING_PAYMENT" ? found.body : null;
  });
  const paid = await call("POST", `/api/psp/charges/${payment.chargeId}/pay`);
  expect(paid.status === 200, `pagar no app do banco deu ${paid.status}`);
  await waitFor("o pedido ser confirmado", async () => {
    const found = await call("GET", `/api/booking/orders/${orderId}`, { token: customer });
    return found.body?.status === "CONFIRMED";
  });

  const mine = (await call("GET", "/api/booking/tickets", { token: customer })).body;
  const bought = seats.map((seat) =>
    mine.find(
      (ticket) =>
        ticket.orderId === orderId &&
        ticket.sectorName === seat.sectorName &&
        ticket.row === seat.row &&
        ticket.number === seat.number,
    ),
  );
  expect(bought.every(Boolean), `${tickets.length} ingresso(s) do pedido ${orderId}`);
  return bought;
}

/** The ids of the first free seats of the event. */
export async function freeSeats(event, count) {
  const map = (await call("GET", `/api/booking/events/${event.id}/seats`)).body;
  const free = map.sectors.flatMap((sector) => sector.seats).filter((seat) => seat.status === "AVAILABLE");
  expect(free.length >= count, `${count} assento(s) livre(s), há ${free.length}`);
  return free.slice(0, count).map((seat) => seat.seatId);
}

/** Holds the seats of the tickets ({ seatId, type }) and places the order; returns the order. */
export async function placeOrder(customer, event, tickets, paymentMethod) {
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

/** Waits for the order to reach one of the statuses and returns the one it reached. */
export async function awaitOrder(customer, orderId, statuses, timeout) {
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
export async function awaitPayment(customer, orderId, statuses, timeout) {
  return waitFor(
    `o pagamento ficar ${statuses.join(" ou ")}`,
    async () => {
      const payment = await call("GET", `/api/payments/orders/${orderId}`, { token: customer });
      return payment.status === 200 && statuses.includes(payment.body.status) ? payment.body : null;
    },
    timeout,
  );
}

/** Waits for the e-mail with the order's tickets to land in the inbox and returns it, as Mailpit describes it. */
export async function awaitTicketEmail(orderId, timeout) {
  return waitFor(
    `o e-mail com os ingressos chegar em ${INBOX}`,
    async () => {
      const inbox = await fromInbox("/api/v1/messages");
      const found = inbox?.messages.find((one) => one.MessageID.startsWith(`${orderId}@`));
      return found ? fromInbox(`/api/v1/message/${found.ID}`) : null;
    },
    timeout,
  );
}

/** Null while Mailpit does not answer. */
async function fromInbox(path) {
  try {
    const response = await fetch(`${INBOX}${path}`);
    return response.ok ? await response.json() : null;
  } catch {
    return null;
  }
}

export async function expectSeats(event, seatIds, status) {
  await waitFor(`os assentos ficarem ${status}`, async () => {
    const map = (await call("GET", `/api/booking/events/${event.id}/seats`)).body;
    const seats = map.sectors.flatMap((sector) => sector.seats).filter((seat) => seatIds.includes(seat.seatId));
    return seats.every((seat) => seat.status === status);
  });
}

/** Past the order's deadline, plus the expiration job's round and some slack. */
export function untilPastDue(order) {
  return Math.max(Date.parse(order.expiresAt) - Date.now(), 0) + 30_000;
}

async function created(token, path, body) {
  const response = await call("POST", path, { token, body });
  expect(response.status === 201, `POST ${path} deu ${response.status}: ${JSON.stringify(response.body)}`);
  return response.body;
}

/** One call through the site's address; the body comes back parsed when it is JSON. */
export async function call(method, path, { token, body, headers = {} } = {}) {
  const response = await fetch(`${BASE}${path}`, {
    method,
    headers: {
      ...headers,
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...(body ? { "Content-Type": "application/json" } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await response.text();
  let parsed = text;
  try {
    parsed = text ? JSON.parse(text) : null;
  } catch {
    // Not JSON: keep the text for the error message
  }
  return { status: response.status, headers: response.headers, body: parsed };
}

export async function waitFor(description, attempt, timeout = 30_000) {
  const deadline = Date.now() + timeout;
  while (Date.now() < deadline) {
    const result = await attempt();
    if (result) {
      return result;
    }
    await sleep(500);
  }
  fail(`cansei de esperar ${description} (${Math.round(timeout / 1000)}s)`);
}

export function sleep(millis) {
  return new Promise((resolve) => setTimeout(resolve, millis));
}

export function compose(...args) {
  console.log(`    docker compose ${args.join(" ")}`);
  execFileSync("docker", ["compose", ...args], { cwd: ROOT, stdio: "ignore" });
}

/** What a compose service logged since that moment (an ISO time), without the service's prefix. */
export function logs(service, since) {
  return execFileSync("docker", ["compose", "logs", "--no-log-prefix", "--since", since, service], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 64 * 1024 * 1024,
  });
}

/** Docker's health status of a compose service: starting, healthy or unhealthy. */
export function health(service) {
  const id = execFileSync("docker", ["compose", "ps", "-q", service], { cwd: ROOT, encoding: "utf8" }).trim();
  if (!id) {
    return "missing";
  }
  return execFileSync("docker", ["inspect", "-f", "{{.State.Health.Status}}", id], { encoding: "utf8" }).trim();
}

export function expect(condition, message) {
  if (!condition) {
    fail(message);
  }
}

export function fail(message) {
  console.error(`FALHOU: ${message}`);
  process.exit(1);
}

function readDotEnv(path) {
  if (!existsSync(path)) {
    return {};
  }
  return Object.fromEntries(
    readFileSync(path, "utf8")
      .split(/\r?\n/)
      .filter((line) => /^[A-Z_][A-Z0-9_]*=/.test(line))
      .map((line) => [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)]),
  );
}
