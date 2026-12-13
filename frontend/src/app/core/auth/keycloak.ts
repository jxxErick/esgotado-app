import { DOCUMENT } from '@angular/common';
import { InjectionToken, inject } from '@angular/core';
import Keycloak from 'keycloak-js';

/** What the site uses of keycloak-js, so tests can stand in for Keycloak. */
export type KeycloakClient = Pick<
  Keycloak,
  | 'init'
  | 'login'
  | 'logout'
  | 'updateToken'
  | 'clearToken'
  | 'authenticated'
  | 'token'
  | 'tokenParsed'
>;

/** The realm's public client for the site: authorization code with PKCE (RF29, docs/02-design.md §9). */
export const KEYCLOAK = new InjectionToken<KeycloakClient>('KEYCLOAK', {
  providedIn: 'root',
  factory: () =>
    new Keycloak({
      url: `${inject(DOCUMENT).location.origin}/auth`,
      realm: 'soldout',
      clientId: 'soldout-web',
    }),
});
