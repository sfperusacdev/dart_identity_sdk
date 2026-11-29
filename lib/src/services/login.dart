import 'package:dart_identity_sdk/dart_identity_sdk.dart';
import 'package:dart_identity_sdk/src/env/env.dart';

class LoginService {
  Future<bool> login({
    required String licence,
    required String deviceid,
    required String deviceName,
    required String empresa,
    required String username,
    required String password,
    required String profileID,
    Future<bool> Function(TimeReferenceStatus status)? onTimeWarning,
  }) async {
    final uri = ApiService.buildUri(
      await LicenceManagerSDK.identityUrl(),
      "/v1/login",
    );
    SessionManagerSDK.setIdentityServerURL(uri.toString());
    final time = await TimeManagerSDK.synchronize();
    if (!time.canContinue) {
      throw StateError(
          'No se pudo obtener una referencia horaria. Verifica la conexión e intenta nuevamente.');
    }
    if (time.status.quality == TimeReferenceQuality.degraded) {
      final confirmed = await onTimeWarning?.call(time.status) ?? false;
      if (!confirmed) return false;
    }
    await SessionManagerSDK.login(
      licence: licence,
      deviceid: deviceid,
      deviceName: deviceName,
      empresa: empresa,
      username: username,
      password: password,
      appID: EnvConfig.appID,
      appVersion: ApplicationInfo.appVersion,
      profileID: profileID,
    );
    AppPreferences.setUpDomain(empresa);
    await AppPreferences.syncPreferences();
    LOG.printInfo(
        ["LOGIN", "DeviceID:", "$deviceid,", "DeviceName:", "$deviceName,"]);
    return true;
  }
}
