import { DOCUMENT } from '@angular/common';
import { Injectable, computed, inject, signal } from '@angular/core';
import { KEYCLOAK } from './keycloak';

export type Role = 'customer' | 'organizer' | 'gate' | 'admin';

const ROLES: readonly Role[] = ['customer', 'organizer', 'gate', 'admin'];

/** How long the site waits for Keycloak before opening logged out. */
const START_TIMEOUT_MS = 5000;

/** A token this close to the end is refreshed before it goes out. */
const MIN_VALIDITY_SECONDS = 30;

export interface AuthUser {
  readonly id: string;
  readonly name: string;
  readonly roles: readonly Role[];
}

/** Who is logged in, with the realm roles from the token (RF29). The token itself stays in memory only. */
@Injectable({ providedIn: 'root' })
export class AuthService {
  private readonly keycloak = inject(KEYCLOAK);
  private readonly location = inject(DOCUMENT).location;
  private readonly current = signal<AuthUser | null>(null);

  readonly user = this.current.asReadonly();
  readonly loggedIn = computed(() => this.current() !== null);

  /**
   * Runs before the first navigation: finishes a login coming back from Keycloak, or quietly finds a session that is
   * still open (check-sso in a hidden iframe). If Keycloak does not answer in time, the site opens logged out.
   */
  async start(): Promise<void> {
    const ready = this.keycloak
      .init({
        onLoad: 'check-sso',
        pkceMethod: 'S256',
        silentCheckSsoRedirectUri: `${this.location.origin}/silent-check-sso.html`,
        checkLoginIframe: false,
      })
      .then(() => this.syncUser())
      .catch(() => this.current.set(null));
    await Promise.race([ready, delay(START_TIMEOUT_MS)]);
  }

  hasRole(role: Role): boolean {
    return this.current()?.roles.includes(role) ?? false;
  }

  /** Goes to Keycloak's login page and comes back to {@code returnTo}, a path of this site. */
  login(returnTo: string): Promise<void> {
    return this.keycloak.login({ redirectUri: this.location.origin + returnTo, locale: 'pt-BR' });
  }

  logout(): Promise<void> {
    return this.keycloak.logout({ redirectUri: `${this.location.origin}/` });
  }

  /** A token good for at least 30 more seconds, refreshed when needed; null when nobody is logged in. */
  async accessToken(): Promise<string | null> {
    if (!this.keycloak.authenticated) {
      return null;
    }
    try {
      await this.keycloak.updateToken(MIN_VALIDITY_SECONDS);
      return this.keycloak.token ?? null;
    } catch {
      // The session ended at Keycloak: carry on logged out
      await this.keycloak.clearToken();
      this.current.set(null);
      return null;
    }
  }

  private syncUser(): void {
    const claims = this.keycloak.authenticated ? this.keycloak.tokenParsed : undefined;
    if (!claims?.sub) {
      this.current.set(null);
      return;
    }
    const realmRoles = claims.realm_access?.roles ?? [];
    const name: unknown = claims['given_name'] ?? claims['preferred_username'];
    this.current.set({
      id: claims.sub,
      name: typeof name === 'string' && name ? name : 'você',
      roles: ROLES.filter((role) => realmRoles.includes(role)),
    });
  }
}

function delay(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}
