import { TestBed } from '@angular/core/testing';
import { fakeKeycloak } from '../../../testing/fake-keycloak';
import { AuthService } from './auth.service';
import { KEYCLOAK, KeycloakClient } from './keycloak';

describe('AuthService', () => {
  function start(keycloak: KeycloakClient): Promise<AuthService> {
    TestBed.configureTestingModule({ providers: [{ provide: KEYCLOAK, useValue: keycloak }] });
    const auth = TestBed.inject(AuthService);
    return auth.start().then(() => auth);
  }

  it('starts with PKCE and a silent check for an open session', async () => {
    const keycloak = fakeKeycloak();

    await start(keycloak);

    expect(keycloak.init).toHaveBeenCalledWith(
      expect.objectContaining({
        onLoad: 'check-sso',
        pkceMethod: 'S256',
        silentCheckSsoRedirectUri: `${location.origin}/silent-check-sso.html`,
      }),
    );
  });

  it('reads the user and the known realm roles from the token', async () => {
    const auth = await start(
      fakeKeycloak({ id: 'u-1', name: 'Bia', roles: ['customer', 'organizer'] }),
    );

    expect(auth.user()).toEqual({ id: 'u-1', name: 'Bia', roles: ['customer', 'organizer'] });
    expect(auth.hasRole('organizer')).toBe(true);
    expect(auth.hasRole('gate')).toBe(false);
  });

  it('opens logged out when Keycloak fails', async () => {
    const keycloak = fakeKeycloak();
    vi.mocked(keycloak.init).mockRejectedValue(new Error('down'));

    const auth = await start(keycloak);

    expect(auth.loggedIn()).toBe(false);
  });

  it('refreshes the token before handing it out', async () => {
    const keycloak = fakeKeycloak({ roles: ['customer'] });
    const auth = await start(keycloak);

    expect(await auth.accessToken()).toBe('token-of-the-user');
    expect(keycloak.updateToken).toHaveBeenCalledWith(30);
  });

  it('logs out locally when the session ended at Keycloak', async () => {
    const keycloak = fakeKeycloak({ roles: ['customer'] });
    vi.mocked(keycloak.updateToken).mockRejectedValue(new Error('expired'));
    const auth = await start(keycloak);

    expect(await auth.accessToken()).toBeNull();
    expect(keycloak.clearToken).toHaveBeenCalled();
    expect(auth.loggedIn()).toBe(false);
  });

  it('comes back to the same page after the login', async () => {
    const keycloak = fakeKeycloak();
    const auth = await start(keycloak);

    await auth.login('/eventos/e-1');

    expect(keycloak.login).toHaveBeenCalledWith({
      redirectUri: `${location.origin}/eventos/e-1`,
      locale: 'pt-BR',
    });
  });
});
