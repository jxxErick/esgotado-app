import { HttpClient, provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { firstValueFrom } from 'rxjs';
import { fakeKeycloak } from '../../../testing/fake-keycloak';
import { AuthService } from '../auth/auth.service';
import { KEYCLOAK, KeycloakClient } from '../auth/keycloak';
import { authInterceptor } from './auth.interceptor';

describe('authInterceptor', () => {
  async function setUp(keycloak: KeycloakClient) {
    TestBed.configureTestingModule({
      providers: [
        { provide: KEYCLOAK, useValue: keycloak },
        provideHttpClient(withInterceptors([authInterceptor])),
        provideHttpClientTesting(),
      ],
    });
    await TestBed.inject(AuthService).start();
    return { http: TestBed.inject(HttpClient), backend: TestBed.inject(HttpTestingController) };
  }

  /** Lets the token promise settle, then the request reaches the backend. */
  async function settle(): Promise<void> {
    await new Promise((resolve) => setTimeout(resolve));
  }

  it('sends the token to our API', async () => {
    const { http, backend } = await setUp(fakeKeycloak({ roles: ['customer'] }));

    const answer = firstValueFrom(http.get('/api/booking/orders'));
    await settle();
    const request = backend.expectOne('/api/booking/orders');
    request.flush([]);
    await answer;

    expect(request.request.headers.get('Authorization')).toBe('Bearer token-of-the-user');
  });

  it('never sends the token anywhere else', async () => {
    const { http, backend } = await setUp(fakeKeycloak({ roles: ['customer'] }));

    const answer = firstValueFrom(http.get('https://example.com/api/x'));
    await settle();
    const request = backend.expectOne('https://example.com/api/x');
    request.flush({});
    await answer;

    expect(request.request.headers.has('Authorization')).toBe(false);
  });

  it('sends no token for a visitor', async () => {
    const { http, backend } = await setUp(fakeKeycloak());

    const answer = firstValueFrom(http.get('/api/catalog/events'));
    await settle();
    const request = backend.expectOne('/api/catalog/events');
    request.flush({});
    await answer;

    expect(request.request.headers.has('Authorization')).toBe(false);
  });
});
