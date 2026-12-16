/** Why the camera did not open, in words for the gate staff. */
export class CameraProblem {
  constructor(readonly message: string) {}

  /** Browsers give the camera only to https pages and localhost. */
  static insecure(): CameraProblem {
    return new CameraProblem(
      'A câmera só abre com o site em https ou em localhost. Enquanto isso, use o campo do código.',
    );
  }

  static from(error: unknown): CameraProblem {
    switch (nameOf(error)) {
      case 'NotAllowedError':
      case 'SecurityError':
        return new CameraProblem(
          'O navegador não deixou usar a câmera. Libere a câmera para este site e tente de novo.',
        );
      case 'NotFoundError':
      case 'OverconstrainedError':
        return new CameraProblem('Não encontramos uma câmera neste aparelho.');
      case 'NotReadableError':
      case 'AbortError':
        return new CameraProblem(
          'A câmera está ocupada por outro app. Feche o outro app e tente de novo.',
        );
      default:
        return new CameraProblem('Não foi possível abrir a câmera. Tente de novo.');
    }
  }
}

function nameOf(error: unknown): string {
  return typeof error === 'object' && error !== null && 'name' in error ? String(error.name) : '';
}
