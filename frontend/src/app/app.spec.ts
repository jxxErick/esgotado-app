import { provideHttpClient } from '@angular/common/http';
import { provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter, withComponentInputBinding } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { FakeUser, fakeKeycloak } from '../testing/fake-keycloak';
import { App } from './app';
import { routes } from './app.routes';
import { AuthService } from './core/auth/auth.service';
import { KEYCLOAK } from './core/auth/keycloak';

describe('App', () => {
  async function setUp(user?: FakeUser): Promise<void> {
    TestBed.configureTestingModule({
      imports: [App],
      providers: [
        { provide: KEYCLOAK, useValue: fakeKeycloak(user) },
        provideRouter(routes, withComponentInputBinding()),
        provideHttpClient(),
        provideHttpClientTesting(),
      ],
    });
    await TestBed.inject(AuthService).start();
  }

  function headerOf(element: HTMLElement): string {
    return element.querySelector('header')?.textContent ?? '';
  }

  it('shows the brand and the login to a visitor', async () => {
    await setUp();
    const fixture = TestBed.createComponent(App);
    await fixture.whenStable();

    expect(headerOf(fixture.nativeElement)).toContain('Esgotado');
    expect(headerOf(fixture.nativeElement)).toContain('Entrar');
    expect(headerOf(fixture.nativeElement)).not.toContain('Meus ingressos');
  });

  it('shows the customer menu, and the organizer one only to organizers', async () => {
    await setUp({ name: 'Bia', roles: ['customer', 'organizer'] });
    const fixture = TestBed.createComponent(App);
    await fixture.whenStable();

    expect(headerOf(fixture.nativeElement)).toContain('Olá, Bia');
    expect(headerOf(fixture.nativeElement)).toContain('Meus ingressos');
    expect(headerOf(fixture.nativeElement)).toContain('Organizador');
  });

  it('opens the showcase at the root', async () => {
    await setUp();
    const harness = await RouterTestingHarness.create('/');

    expect(harness.routeNativeElement?.textContent).toContain('À venda');
  });

  it('sends unknown addresses to the showcase', async () => {
    await setUp();
    const harness = await RouterTestingHarness.create('/nao-existe');

    expect(harness.routeNativeElement?.textContent).toContain('À venda');
  });
});
