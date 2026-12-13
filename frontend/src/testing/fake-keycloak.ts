import { vi } from 'vitest';
import { Role } from '../app/core/auth/auth.service';
import { KeycloakClient } from '../app/core/auth/keycloak';

export interface FakeUser {
  readonly id?: string;
  readonly name?: string;
  readonly roles: readonly Role[];
}

/** Keycloak as the site sees it, logged in as {@code user} or logged out; every call is a spy. */
export function fakeKeycloak(user?: FakeUser): KeycloakClient {
  return {
    authenticated: user !== undefined,
    token: user ? 'token-of-the-user' : undefined,
    tokenParsed: user
      ? {
          sub: user.id ?? 'user-1',
          given_name: user.name ?? 'Ana',
          realm_access: { roles: [...user.roles] },
        }
      : undefined,
    init: vi.fn(async () => user !== undefined),
    login: vi.fn(async () => undefined),
    logout: vi.fn(async () => undefined),
    updateToken: vi.fn(async () => false),
    clearToken: vi.fn(),
  };
}
