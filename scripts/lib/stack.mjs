// What the scripts share: the compose stack's address, logins, calls through the gateway and patience.
// Reads DEMO_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

export const ROOT = fileURLToPath(new URL("../..", import.meta.url));
export const env = { ...readDotEnv(`${ROOT}.env`), ...process.env };
export const BASE = env.BASE_URL ?? `http://localhost:${env.PORT ?? 8040}`;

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

/**
 * Creates a venue with one sector, an event on it, prices it at 60 and publishes it; waits for booking to see it. The
 * event has no waiting room unless one is given.
 */
export async function publishEvent(
  organizer,
  label,
  { rowCount = 2, seatsPerRow = 5, waitingRoom = { enabled: false, batchSize: 50, intervalSeconds: 10 } } = {},
) {
  const tag = Date.now().toString(36);
  const venue = await created(organizer, "/api/catalog/venues", {
    name: `Sala Fumaça ${tag}`,
    city: "Natal",
    address: "Rua Chile, 3",
    sectors: [{ name: "Plateia", rowCount, seatsPerRow }],
  });
  const startsAt = new Date(Date.now() + 30 * 86_400_000).toISOString().slice(0, 11) + "23:00:00Z";
  const draft = await created(organizer, "/api/catalog/events", {
    venueId: venue.id,
    title: `Fumaça do ${label} ${tag}`,
    category: "SHOW",
    startsAt,
    maxSeatsPerOrder: 4,
    waitingRoom,
  });
  const priced = await call("PUT", `/api/catalog/events/${draft.id}/prices`, {
    token: organizer,
    body: { prices: [{ sectorId: venue.sectors[0].id, price: 60.0 }] },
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
