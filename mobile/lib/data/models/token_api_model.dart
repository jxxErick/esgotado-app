import 'dart:convert';

/// A token of Keycloak: three parts, and the one in the middle is what it says.
///
/// The last one, the signature, is for tokens that come through others: these
/// come straight from the server.
extension type const TokenApiModel(String _text) {
  /// Null when it is not one that can be read.
  Map<String, Object?>? get claims {
    if (_text.split('.') case [_, final middle, _]) {
      try {
        final bytes = base64Url.decode(base64Url.normalize(middle));
        if (jsonDecode(utf8.decode(bytes)) case final Map<String, Object?> it) {
          return it;
        }
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  /// What the person does at the shows, by the names that the realm gives.
  Set<String> get roles => switch (claims) {
    {'realm_access': {'roles': final List<Object?> roles}} => {
      ...roles.whereType<String>(),
    },
    _ => const {},
  };
}
