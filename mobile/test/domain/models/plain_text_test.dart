import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/plain_text.dart';

void main() {
  test('accents, capitals and spaces around make no difference', () {
    expect(' João Pessoa '.plain, 'joao pessoa');
    expect('SÃO LUÍS'.plain, 'sao luis');
    expect('Àgua, pôr, vovó, êxito, pinguço, ü'.plain, contains('pinguco'));
  });

  test('what has no accent stays as it is', () {
    expect('recife 2'.plain, 'recife 2');
  });

  test('the alphabetical order knows accents too, and repeats nothing', () {
    expect(['Olinda', 'Belém', 'Águas Belas', 'Olinda', 'Óbidos'].inOrder, [
      'Águas Belas',
      'Belém',
      'Óbidos',
      'Olinda',
    ]);
  });
}
