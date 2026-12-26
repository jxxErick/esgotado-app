#!/usr/bin/env node
// Puts the phone app's client in a Keycloak that is already running: node scripts/add-mobile-client.mjs
//
// Keycloak reads infra/keycloak/realm-soldout.json only while the realm does not exist, so a stack from before the app
// does not know the soldout-mobile client. This copies it from that same file, creating it or putting it back as it is
// there, and then asks for the login page the way the app does. It can run again, and changes nothing else.
//
// It reads KEYCLOAK_ADMIN_PASSWORD (and PORT) from .env, or from the environment, and never prints passwords or tokens.

import { readFileSync } from "node:fs";
import { APP_CLIENT, RETURN_ADDRESS, openLoginPage } from "./lib/app-login.mjs";
import { ROOT, keycloakAdmin } from "./lib/stack.mjs";

const CLIENTS = "/admin/realms/soldout/clients";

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
await openLoginPage();
console.log(`ok  a página de login abre para o app, que volta por ${RETURN_ADDRESS}`);
console.log("tudo certo");
