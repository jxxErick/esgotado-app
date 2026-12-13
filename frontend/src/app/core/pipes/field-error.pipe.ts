import { Pipe, PipeTransform } from '@angular/core';
import { AbstractControl, ValidationErrors } from '@angular/forms';

/**
 * What is wrong with a field, in pt-BR, once the user has left it (or tried to send the form); null while it is fine.
 * Impure on purpose: the control keeps its identity while its state changes.
 */
@Pipe({ name: 'fieldError', pure: false })
export class FieldErrorPipe implements PipeTransform {
  transform(control: AbstractControl | null | undefined): string | null {
    if (!control || !control.invalid || !control.touched) {
      return null;
    }
    return messageOf(control.errors ?? {});
  }
}

function messageOf(errors: ValidationErrors): string {
  if (errors['required']) {
    return 'Preencha este campo.';
  }
  if (errors['maxlength']) {
    return `Use até ${errors['maxlength'].requiredLength} caracteres.`;
  }
  if (errors['min']) {
    return `O mínimo é ${Number(errors['min'].min).toLocaleString('pt-BR')}.`;
  }
  if (errors['max']) {
    return `O máximo é ${Number(errors['max'].max).toLocaleString('pt-BR')}.`;
  }
  if (errors['future']) {
    return 'Escolha uma data no futuro.';
  }
  return 'Confira este campo.';
}
