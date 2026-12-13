import { HttpErrorResponse } from '@angular/common/http';

const TYPE_PREFIX = 'urn:soldout:problem:';

/**
 * An RFC 9457 problem from the API, ready to show: the services and the gateway write the title and the detail in
 * pt-BR (docs/02-design.md §8). Errors with no problem in the body (no network, a proxy page) get one here.
 */
export class ApiProblem {
  constructor(
    readonly status: number,
    readonly type: string,
    readonly title: string,
    readonly detail: string,
    readonly fields: Readonly<Record<string, string>> = {},
    readonly properties: Readonly<Record<string, unknown>> = {},
  ) {}

  /** {@code problem.is('seat-unavailable')} instead of comparing whole URNs. */
  is(type: string): boolean {
    return this.type === TYPE_PREFIX + type;
  }

  static from(error: unknown): ApiProblem {
    if (error instanceof ApiProblem) {
      return error;
    }
    if (error instanceof HttpErrorResponse) {
      return fromResponse(error);
    }
    return generic(
      0,
      'unexpected',
      'Erro inesperado',
      'Algo deu errado. Tente de novo em instantes.',
    );
  }
}

function fromResponse(error: HttpErrorResponse): ApiProblem {
  if (error.status === 0) {
    return generic(
      0,
      'offline',
      'Sem conexão',
      'Não foi possível falar com o servidor. Confira a sua internet e tente de novo.',
    );
  }
  const body: Record<string, unknown> = isRecord(error.error) ? error.error : {};
  const { type, title, status, detail, fields, ...properties } = body;
  if (typeof title === 'string' && typeof detail === 'string') {
    return new ApiProblem(
      typeof status === 'number' ? status : error.status,
      typeof type === 'string' ? type : TYPE_PREFIX + 'request-failed',
      title,
      detail,
      textsOf(fields),
      properties,
    );
  }
  return error.status >= 500
    ? generic(
        error.status,
        'service-unavailable',
        'Serviço indisponível',
        'O serviço está fora do ar agora. Tente de novo em instantes.',
      )
    : generic(
        error.status,
        'request-failed',
        'Não foi possível atender',
        'Não foi possível atender o pedido.',
      );
}

function generic(status: number, type: string, title: string, detail: string): ApiProblem {
  return new ApiProblem(status, TYPE_PREFIX + type, title, detail);
}

function textsOf(fields: unknown): Record<string, string> {
  if (!isRecord(fields)) {
    return {};
  }
  return Object.fromEntries(
    Object.entries(fields).map(([name, message]) => [name, String(message)]),
  );
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}
