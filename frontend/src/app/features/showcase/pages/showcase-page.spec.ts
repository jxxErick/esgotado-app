import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { Router, provideRouter, withComponentInputBinding } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { button, textOf, type } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { ShowcaseEvent } from '../models/showcase';
import { ShowcasePage } from './showcase-page';

const EVENT: ShowcaseEvent = {
  id: 'e-1',
  title: 'Noite do Rock',
  category: 'SHOW',
  startsAt: '2027-03-20T23:00:00Z',
  venueName: 'Arena Recife',
  city: 'Recife',
  priceFrom: 90,
  waitingRoomEnabled: true,
};

describe('ShowcasePage', () => {
  function setUp(): HttpTestingController {
    TestBed.configureTestingModule({
      providers: [
        provideRouter([{ path: '', component: ShowcasePage }], withComponentInputBinding()),
        provideHttpClient(),
        provideHttpClientTesting(),
        ...PT_BR,
      ],
    });
    return TestBed.inject(HttpTestingController);
  }

  it('searches with the filters of the address, pages counted from 1', async () => {
    const backend = setUp();
    const harness = await RouterTestingHarness.create(
      '/?q=rock&categoria=SHOW&cidade=Recife&pagina=2',
    );

    const request = backend.expectOne((candidate) => candidate.url === '/api/catalog/events');
    expect(request.request.params.get('q')).toBe('rock');
    expect(request.request.params.get('category')).toBe('SHOW');
    expect(request.request.params.get('city')).toBe('Recife');
    expect(request.request.params.get('page')).toBe('1');
    request.flush({ events: [EVENT], page: 1, size: 12, totalEvents: 13, totalPages: 2 });
    await harness.fixture.whenStable();

    const text = textOf(harness.routeNativeElement);
    expect(text).toContain('Noite do Rock');
    expect(text).toContain('Fila virtual');
    expect(text).toMatch(/a partir de R\$ 90,00/);
    expect(text).toContain('13 eventos');
    expect(text).toContain('Página 2 de 2');
  });

  it('says so when nothing matches the search', async () => {
    const backend = setUp();
    const harness = await RouterTestingHarness.create('/?q=nada');

    backend
      .expectOne((candidate) => candidate.url === '/api/catalog/events')
      .flush({ events: [], page: 0, size: 12, totalEvents: 0, totalPages: 0 });
    await harness.fixture.whenStable();

    expect(textOf(harness.routeNativeElement)).toContain('Nenhum evento encontrado');
  });

  it('puts the search in the address, so it can be shared', async () => {
    const backend = setUp();
    const harness = await RouterTestingHarness.create('/');
    backend
      .expectOne((candidate) => candidate.url === '/api/catalog/events')
      .flush({ events: [], page: 0, size: 12, totalEvents: 0, totalPages: 0 });
    await harness.fixture.whenStable();

    type(harness.routeNativeElement?.querySelector('#search-text'), ' jazz ');
    button(harness.routeNativeElement, 'Buscar').click();

    const search = await vi.waitFor(() =>
      backend.expectOne((candidate) => candidate.url === '/api/catalog/events'),
    );
    expect(search.request.params.get('q')).toBe('jazz');
    expect(TestBed.inject(Router).url).toBe('/?q=jazz');
  });
});
