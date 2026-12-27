#!/usr/bin/env node
// Puts the phone app's client and the login page's look in a Keycloak that is already running:
// node scripts/add-mobile-client.mjs
//
// Keycloak reads infra/keycloak/realm-soldout.json only while the realm does not exist, so a stack from before the app
// does not know the soldout-mobile client, and its login page has Keycloak's own look and goes dark along with the
// phone. This copies all three from that same file, creating the client or putting it back as it is there, and asks for
// the login page the way the app does. It can run again, and changes nothing else.
//
// It reads KEYCLOAK_ADMIN_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { readFileSync } from "node:fs";
import { APP_CLIENT, RETURN_ADDRESS, openLoginPage } from "./lib/app-login.mjs";
import { ROOT, expect, keycloakAdmin } from "./lib/stack.mjs";

const REALM = "/admin/realms/soldout";
const CLIENTS = `${REALM}/clients`;

const realm = JSON.parse(readFileSync(`${ROOT}infra/keycloak/realm-soldout.json`, "utf8"));
const wanted = realm.clients.find((client) => client.clientId === APP_CLIENT);

const [current] = await keycloakAdmin("GET", `${CLIENTS}?clientId=${APP_CLIENT}`);
if (current) {
  await keycloakAdmin("PUT", `${CLIENTS}/${current.id}`, {
    ...current,
    ...wanted,
    attributes: { ...current.attributes, ...wanted.attributes },
  });
  console.log(`ok  o cliente ${APP_CLIENT} já existia e ficou como no arquivo do realm`);
} else {
  await keycloakAdmin("POST", CLIENTS, wanted);
  console.log(`ok  cliente ${APP_CLIENT} criado`);
}

// Keycloak drops the attributes that are left out, so the ones that it has go back along
const { attributes } = await keycloakAdmin("GET", REALM);
await keycloakAdmin("PUT", REALM, {
  loginTheme: realm.loginTheme,
  attributes: { ...attributes, ...realm.attributes },
});

const { page } = await openLoginPage();
const html = await page.text();
// Without the theme's folder Keycloak falls back to its own look, and says so only in the log
expect(
  html.includes("/css/soldout.css"),
  "o contêiner do Keycloak é de antes do tema: rode docker compose up -d --no-deps keycloak e depois este script",
);
expect(!html.includes("prefers-color-scheme: dark"), "a página de login ainda escurece com o celular");
console.log(`ok  a página de login abre para o app com a cara do site, sempre clara, e volta por ${RETURN_ADDRESS}`);
console.log("tudo certo");
