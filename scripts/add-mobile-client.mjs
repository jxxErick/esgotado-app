#!/usr/bin/env node
// Puts the phone app's client in a Keycloak that is already running: node scripts/add-mobile-client.mjs
//
// Keycloak reads infra/keycloak/realm-soldout.json only while the realm does not exist, so a stack from before the app
// does not know the soldout-mobile client. This copies it from that same file, creating it or putting it back as it is
// there, and then asks for the login page the way the app does. It can run again, and changes nothing else.
//
// It reads KEYCLOAK_ADMIN_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { createHash, randomBytes } from "node:crypto";
import { readFileSync } from "node:fs";
import { BASE, ROOT, expect, keycloakAdmin } from "./lib/stack.mjs";

const CLIENTS = "/admin/realms/soldout/clients";

const realm = JSON.parse(readFileSync(`${ROOT}infra/keycloak/realm-soldout.json`, "utf8"));
const wanted = realm.clients.find((client) => client.clientId === "soldout-mobile");

const [current] = await keycloakAdmin("GET", `${CLIENTS}?clientId=${wanted.clientId}`);
if (current) {
  await keycloakAdmin("PUT", `${CLIENTS}/${current.id}`, {
    ...current,
    ...wanted,
    attributes: { ...current.attributes, ...wanted.attributes },
  });
  console.log(`ok  o cliente ${wanted.clientId} já existia e ficou como no arquivo do realm`);
} else {
  await keycloakAdmin("POST", CLIENTS, wanted);
  console.log(`ok  cliente ${wanted.clientId} criado`);
}
await opensTheLoginPage();
console.log("tudo certo");

/** With the app's address, PKCE and the 30-day login: whatever the client lacks comes back as an error instead. */
async function opensTheLoginPage() {
  const page = await fetch(
    `${BASE}/auth/realms/soldout/protocol/openid-connect/auth?${new URLSearchParams({
      client_id: wanted.clientId,
      redirect_uri: wanted.redirectUris[0],
      response_type: "code",
      scope: "openid offline_access",
      code_challenge: createHash("sha256").update(randomBytes(32)).digest("base64url"),
      code_challenge_method: "S256",
    })}`,
    { redirect: "manual" },
  );
  const refusal = new URL(page.headers.get("location") ?? BASE).searchParams.get("error_description");
  expect(page.status === 200, `a página de login do app deu ${page.status}${refusal ? `: ${refusal}` : ""}`);
  console.log(`ok  a página de login abre para o app, que volta por ${wanted.redirectUris[0]}`);
}
