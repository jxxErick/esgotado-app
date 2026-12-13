import { Component } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { FakeUser, fakeKeycloak } from '../../../testing/fake-keycloak';
import { AuthService } from './auth.service';
import { KEYCLOAK } from './keycloak';
import { requireRole } from './role.guard';

@Component({ template: 'painel do organizador' })
class OrganizerScreen {}

@Component({ template: 'sem acesso' })
class DeniedScreen {}

describe('requireRole', () => {
  async function visit(user?: FakeUser) {
    const keycloak = fakeKeycloak(user);
    TestBed.configureTestingModule({
      providers: [
        { provide: KEYCLOAK, useValue: keycloak },
        provideRouter([
          {
            path: 'organizador',
            component: OrganizerScreen,
            canActivate: [requireRole('organizer')],
          },
          { path: 'sem-acesso', component: DeniedScreen },
        ]),
      ],
    });
    await TestBed.inject(AuthService).start();
    const harness = await RouterTestingHarness.create();
    await harness.navigateByUrl('/organizador');
    return { keycloak, text: harness.routeNativeElement?.textContent ?? '' };
  }

  it('lets in who has the role', async () => {
    const { text } = await visit({ roles: ['customer', 'organizer'] });

    expect(text).toContain('painel do organizador');
  });

  it('sends a visitor to the login, to come back to the same address', async () => {
    const { keycloak, text } = await visit();

    expect(text).not.toContain('painel do organizador');
    expect(keycloak.login).toHaveBeenCalledWith(
      expect.objectContaining({ redirectUri: `${location.origin}/organizador` }),
    );
  });

  it('shows "sem acesso" to a user without the role', async () => {
    const { text } = await visit({ roles: ['customer'] });

    expect(text).toContain('sem acesso');
  });
});
