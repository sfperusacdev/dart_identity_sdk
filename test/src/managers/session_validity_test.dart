import 'dart:convert';

import 'package:dart_identity_sdk/src/managers/application_preferences.dart';
import 'package:dart_identity_sdk/src/managers/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _token(DateTime expiry) {
  final payload = base64Url.encode(utf8.encode(
    jsonEncode({'exp': expiry.millisecondsSinceEpoch ~/ 1000}),
  ));
  return 'header.$payload.signature';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('default session validity follows JWT exp, not the login day', () async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.initialize();
    final now = DateTime.now();
    await AppPreferences.global.setString(
      'dart_identity_sdk_session_storage',
      jsonEncode({
        'time_stamp':
            now.subtract(const Duration(days: 2)).millisecondsSinceEpoch,
        'token': _token(now.add(const Duration(hours: 2))),
      }),
    );

    expect(SessionManagerSDK.hasValidSession(), isTrue);
    final session = SessionManagerSDK.getCurrentSession()!;
    session.token = _token(now.subtract(const Duration(minutes: 1)));
    expect(SessionManagerSDK.hasValidSession(), isFalse);
    session.token = 'bad-token';
    expect(SessionManagerSDK.hasValidSession(), isFalse);

    SessionManagerSDK.setSessionValidityRule((loginDate, _) => true);
    expect(SessionManagerSDK.hasValidSession(), isTrue);
    session.timeStamp = null;
    expect(SessionManagerSDK.hasValidSession(), isFalse);
  });
}
