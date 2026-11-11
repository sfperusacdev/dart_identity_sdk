import 'dart:convert';

import 'package:dart_identity_sdk/src/managers/jwt_expiration.dart';
import 'package:flutter_test/flutter_test.dart';

String tokenWithExpiry(Object? exp) {
  final payload = base64Url.encode(utf8.encode(jsonEncode({'exp': exp})));
  return 'header.$payload.signature';
}

void main() {
  group('jwtExpiration', () {
    test('reads exp as Unix seconds, independently of the local day', () {
      final expiration = DateTime.utc(2026, 11, 12, 0, 6, 44);
      expect(
        jwtExpiration(
            tokenWithExpiry(expiration.millisecondsSinceEpoch ~/ 1000)),
        expiration,
      );
    });

    test('returns null for malformed or missing expiry', () {
      expect(jwtExpiration(null), isNull);
      expect(jwtExpiration('not.a.jwt.with.four.parts'), isNull);
      expect(jwtExpiration('header.invalid.signature'), isNull);
      expect(jwtExpiration(tokenWithExpiry('tomorrow')), isNull);
      expect(jwtExpiration(tokenWithExpiry(null)), isNull);
      expect(jwtExpiration(tokenWithExpiry(-1)), isNull);
    });
  });
}
