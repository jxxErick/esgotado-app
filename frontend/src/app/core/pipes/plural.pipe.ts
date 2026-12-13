import { Pipe, PipeTransform } from '@angular/core';

/** {@code {{ 3 | plural: 'assento' : 'assentos' }}} gives "3 assentos". */
@Pipe({ name: 'plural' })
export class PluralPipe implements PipeTransform {
  transform(count: number, one: string, many: string): string {
    return `${count} ${count === 1 ? one : many}`;
  }
}
