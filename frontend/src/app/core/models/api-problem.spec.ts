import { HttpErrorResponse } from '@angular/common/http';
import { ApiProblem } from './api-problem';

describe('ApiProblem', () => {
  it('keeps what the service wrote, field messages and extra properties included', () => {
    const problem = ApiProblem.from(
      new HttpErrorResponse({
        status: 409,
        error: {
          type: 'urn:soldout:problem:active-hold',
          title: 'Reserva em andamento',
          status: 409,
          detail: 'Você já está segurando assentos neste evento.',
          fields: { seatIds: 'Escolha de 1 a 4 assentos.' },
          holdId: 'hold-1',
        },
      }),
    );

    expect(problem.is('active-hold')).toBe(true);
    expect(problem.title).toBe('Reserva em andamento');
    expect(problem.fields).toEqual({ seatIds: 'Escolha de 1 a 4 assentos.' });
    expect(problem.properties['holdId']).toBe('hold-1');
  });

  it('explains a request that never reached the server', () => {
    const problem = ApiProblem.from(new HttpErrorResponse({ status: 0 }));

    expect(problem.title).toBe('Sem conexão');
  });

  it('says the service is down when a proxy answers 5xx without a problem', () => {
    const problem = ApiProblem.from(
      new HttpErrorResponse({ status: 502, error: '<html>Bad Gateway</html>' }),
    );

    expect(problem.status).toBe(502);
    expect(problem.title).toBe('Serviço indisponível');
  });

  it('turns anything else into a generic problem', () => {
    expect(ApiProblem.from(new Error('boom')).title).toBe('Erro inesperado');
  });
});
