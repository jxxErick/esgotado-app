import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/models/token_api_model.dart';

import '../../fakes/fake_keycloak.dart';

void main() {
  test('says what the person does at the shows', () {
    final token = TokenApiModel(
      FakeKeycloak.tokenOf({
        'name': 'João Conceição',
        'realm_access': {
          'roles': ['default-roles-soldout', 'gate'],
        },
      }),
    );

    expect(token.claims, containsPair('name', 'João Conceição'));
    expect(token.roles, {'default-roles-soldout', 'gate'});
  });

  for (final (what, token) in [
    ('that is only a name', 'access-1'),
    ('with nothing in it', ''),
    ('in three parts that say nothing', 'a.b.c'),
    ('that is not in letters', 'a.-w.c'),
    ('with a list in it', 'a.W10.c'),
    ('of somebody with no role', FakeKeycloak.tokenOf({'name': 'Ana'})),
    (
      'with the roles in another way',
      FakeKeycloak.tokenOf({
        'realm_access': {'roles': 'gate'},
      }),
    ),
  ]) {
    test('a token $what gives no role, and no trouble', () {
      expect(TokenApiModel(token).roles, isEmpty);
    });
  }
}
