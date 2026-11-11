import 'dart:async';
import 'dart:convert';
import 'package:dart_identity_sdk/dart_identity_sdk.dart';
import 'package:dart_identity_sdk/kdialogs/src/show_basic_options.dart';
import 'package:dart_identity_sdk/kdialogs/src/show_bottom_alert.dart';
import 'package:dart_identity_sdk/src/entities/refresh_token_response.dart';
import 'package:dart_identity_sdk/src/managers/jwt_expiration.dart';
import 'package:dart_identity_sdk/src/pages/login/login_page.dart';
import 'package:dart_identity_sdk/sqlite/connection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;

const _sessionStorageKey = "dart_identity_sdk_session_storage";

typedef SessionValidityEvaluator = bool Function(
  DateTime loginDate,
  IdentitySessionResponse session,
);

class SessionManagerSDK {
  static List<String>? _minimumRequiredServices;
  static List<String>? _minimumRequiredPermissions;
  static SessionValidityEvaluator? _sessionValidityRule;

  static IdentitySessionResponse? _session;
  static String? _identityURL;
  static Timer? _refreshTimer;
  static Timer? _expiryTimer;
  static Future<void>? _refreshInFlight;
  static VoidCallback? onSessionExpired;
  static VoidCallback? onSessionRejected;

  static bool _firstOpen = false;

  static IdentitySessionResponse? getCurrentSession() {
    if (_session != null) return _session;
    var raw = AppPreferences.global.getString(_sessionStorageKey);
    if (raw == null || raw.isEmpty) return null;
    _session = IdentitySessionResponse.fromJson(raw);
    return _session;
  }

  static void setIdentityServerURL(String url) {
    _identityURL = url;
  }

  static void setMinimumRequiredServices(List<String> services) {
    _minimumRequiredServices = services;
  }

  static void setMinimumRequiredPermissions(List<String> permissions) {
    _minimumRequiredPermissions = permissions;
  }

  static void setSessionValidityRule(SessionValidityEvaluator rule) {
    _sessionValidityRule = rule;
    _scheduleTokenRefresh();
  }

  static String? readFromEnv(String serviceID) {
    if (!dotenv.isInitialized) return "";
    final envKey = serviceID
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '')
        .toUpperCase();

    final value = dotenv.maybeGet(envKey);
    if (value == null || value.isEmpty) return null;

    LOG.printInfo('Resolved "$serviceID" to ENV "$envKey"');

    return value;
  }

  static String? findServiceLocation(String serviceID) {
    if (kDebugMode) {
      final overrideVal = readFromEnv(serviceID);
      if (overrideVal != null && overrideVal.isNotEmpty) return overrideVal;
    }

    final session = getCurrentSession();
    final locations = session?.locations ?? [];
    final index = locations.indexWhere(
      (element) => element.codigo == serviceID,
    );
    if (index == -1) return null;
    return locations[index].location;
  }

  static List<SelectOptionItem> findCompanyBranchs() {
    final session = getCurrentSession();
    final sucursales = session?.sucursales ?? [];
    return sucursales
        .where((s) => s.isDisabled == null || s.isDisabled == false)
        .map(
          (s) => SelectOptionItem(
            s.code ?? "",
            s.description ?? "",
          ),
        )
        .toList();
  }

  static (List<String>, bool) checkDependencies(List<String> dependencies) {
    final session = getCurrentSession();
    final locations = session?.locations ?? [];
    var missing = <String>[];
    for (var service in dependencies) {
      final index = locations.indexWhere((l) => l.codigo == service);
      if (index == -1 ||
          locations[index].location == null ||
          locations[index].location!.isEmpty) {
        missing.add(service);
      }
    }
    return (missing, missing.isEmpty);
  }

  static String? getToken() => _session?.token;

  static String getLicenceCode() => _session?.device?.companyLicenceCode ?? "";

  static String? getProfileID() => _session?.profileID;
  static String? getDeviceID() => _session?.deviceId;

  static String getCompanyCode() => _session?.session?.company ?? "";

  static String? getUsername() => _session?.usuario?.username;

  static String? getReferenceCode() => _session?.usuario?.referenceCode;

  static DateTime? getLastLoginDate() {
    final timestamp = _session?.timeStamp;
    return (timestamp != null)
        ? DateTime.fromMillisecondsSinceEpoch(timestamp, isUtc: true)
        : null;
  }

  static bool hasValidSession() {
    final session = getCurrentSession();
    if (session == null || session.timeStamp == null) return false;
    final lastLogin = getLastLoginDate();
    if (_sessionValidityRule != null) {
      if (lastLogin == null) return false;
      return _sessionValidityRule!(lastLogin, session);
    }
    final expiration = jwtExpiration(session.token);
    return expiration != null && DateTime.now().isBefore(expiration);
  }

  /// Restores refresh scheduling after preferences and the licence provider load.
  static void resumeSession() => _scheduleTokenRefresh();

  static void _scheduleTokenRefresh() {
    _refreshTimer?.cancel();
    _expiryTimer?.cancel();
    if (_sessionValidityRule != null) return;
    final expiration = jwtExpiration(getCurrentSession()?.token);
    if (expiration == null || !hasValidSession()) return;
    final remaining = expiration.difference(DateTime.now());
    _expiryTimer = Timer(remaining, () => onSessionExpired?.call());
    final advance = remaining > const Duration(minutes: 5)
        ? const Duration(minutes: 5)
        : Duration(microseconds: remaining.inMicroseconds ~/ 2);
    _refreshTimer = Timer(remaining - advance, _refreshAutomatically);
  }

  static Future<void> _refreshAutomatically() async {
    if (!hasValidSession()) return;
    try {
      await refreshToken();
    } catch (error) {
      LOG.printWarn('Token refresh failed: $error');
      if (error is _ApiErrorResponse &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        onSessionRejected?.call();
        return;
      }
      if (!hasValidSession()) {
        onSessionExpired?.call();
        return;
      }
      final expiration = jwtExpiration(getCurrentSession()?.token)!;
      final remaining = expiration.difference(DateTime.now());
      // Do not retry indefinitely or after the token has expired.
      final retry = remaining < const Duration(minutes: 1)
          ? remaining
          : const Duration(minutes: 1);
      if (retry > Duration.zero) {
        _refreshTimer = Timer(retry, _refreshAutomatically);
      }
    }
  }

  @Deprecated(
      'Usar checkPermissions en su lugar para validar permisos con sucursal')
  static bool hasPerm(String permission) {
    final permissions = getCurrentSession()?.session?.permissions ?? [];
    return permissions.any((p) => p.id == permission);
  }

  @Deprecated(
      'Usar checkPermissions en su lugar para validar permisos con sucursal')
  static bool hasPermOnBranch(String permission, String branch) {
    final permissions = getCurrentSession()?.session?.permissions ?? [];
    return permissions.any(
        (p) => p.id == permission && (p.companyBrances ?? []).contains(branch));
  }

  /// Verifica si el usuario tiene todos los permisos especificados en `ids`
  /// y si dichos permisos están habilitados para la sucursal actual o global ('*').
  /// Retorna `true` si el usuario es admin o cumple con todas las condiciones,
  /// de lo contrario, retorna `false`
  static bool checkPermissions(List<String> ids, {String? sucursalCodigo}) {
    final permissions = getCurrentSession()?.session?.permissions ?? [];

    for (final id in ids) {
      final isAdmin = permissions.any((p) => p.id == 'admin');
      if (isAdmin) return true;

      final perm = permissions.firstWhere((p) => p.id == id,
          orElse: () => Permission(id: "<NULL>"));
      if (perm.id == "<NULL>") return false;

      final branches = perm.companyBrances ?? [];
      final codigo = sucursalCodigo ?? "@@@@@#\$@@@@@";

      final found = branches.any((b) => b == codigo || b == '*');
      if (!found) return false;
    }

    return true;
  }

  /// Verifica si el usuario tiene al menos uno de los permisos especificados en `ids`,
  /// y si dicho permiso está habilitado para la sucursal actual o global ('*').
  /// Retorna `true` si el usuario es admin o cumple con alguna de las condiciones,
  /// de lo contrario, retorna `false`
  static bool checkAnyPermission(List<String> ids, {String? sucursalCodigo}) {
    final permissions = getCurrentSession()?.session?.permissions ?? [];

    final isAdmin = permissions.any((p) => p.id == 'admin');
    if (isAdmin) return true;

    final codigo = sucursalCodigo ?? '@@@@@#\$@@@@@';

    return ids.any((id) {
      final perm = permissions.firstWhere((p) => p.id == id,
          orElse: () => Permission(id: "<NULL>"));
      if (perm.id == "<NULL>") return false;

      final branches = perm.companyBrances ?? [];
      return branches.any((b) => b == codigo || b == '*');
    });
  }

  /// Verifica si el usuario tiene algún permiso cuyo `id` comience con el prefijo dado
  /// y esté habilitado para la sucursal actual o global ('*').
  /// Retorna `true` si el usuario es admin o cumple con alguna coincidencia,
  /// de lo contrario, retorna `false`
  static bool checkPermissionStartsWith(String prefix,
      {String? sucursalCodigo}) {
    final permissions = getCurrentSession()?.session?.permissions ?? [];

    final isAdmin = permissions.any((p) => p.id == 'admin');
    if (isAdmin) return true;

    final codigo = sucursalCodigo ?? '@@@@@#\$@@@@@';

    return permissions.any((p) {
      if (!(p.id ?? "#").startsWith(prefix)) return false;
      final branches = p.companyBrances ?? [];
      return branches.any((b) => b == codigo || b == '*');
    });
  }

  static List<String> getSubordinates() {
    return getCurrentSession()?.session?.subordinates ?? [];
  }

  static List<String> getSupervisors() {
    return getCurrentSession()?.session?.supervisors ?? [];
  }

  static Future<void> logout(
    BuildContext context, {
    Future<void> Function(BuildContext context)? onSessionEnding,
  }) async {
    _refreshTimer?.cancel();
    _expiryTimer?.cancel();
    _session = null;
    await AppPreferences.global.remove(_sessionStorageKey);
    if (context.mounted) await onSessionEnding?.call(context);
    if (context.mounted) context.go(LoginPage.path);
    _firstOpen = false;
    await LiteConnection.closeIfConnected();
  }

  static Future<void> login({
    required String licence,
    required String deviceid,
    required String deviceName,
    required String empresa,
    required String username,
    required String password,
    required String appID,
    required String appVersion,
    required String profileID,
  }) async {
    final uri = Uri.tryParse(_identityURL ?? "");
    if (uri == null) throw Exception("($_identityURL), no es una url valida");
    final response = await _postLoginRequest(
      uri: uri,
      payload: {
        "empresa": empresa,
        "username": username,
        "password": password,
        "device_id": deviceid,
        "device_name": deviceName,
        "licence": licence,
        "app": appID,
        "version": appVersion,
        "profile_id": profileID,
      },
    );
    final session = IdentitySessionResponse.fromMap(response);
    _firstOpen = true;
    await _persistSession(session.copyWith(
      profileID: profileID,
      deviceId: deviceid,
    ));
  }

  static bool get ifFirstOpen => _firstOpen;

  static Future<void> refreshToken() async {
    if (_refreshInFlight != null) return _refreshInFlight;
    final future = _performRefresh();
    _refreshInFlight = future;
    try {
      await future;
    } finally {
      _refreshInFlight = null;
    }
  }

  static Future<void> _performRefresh() async {
    final currentSession = getCurrentSession();
    if (currentSession == null || !hasValidSession()) return;
    final loginUrl = _identityURL ??
        ApiService.buildUri(
          await LicenceManagerSDK.identityUrl(),
          '/v1/login',
        ).toString();
    final uri = Uri.parse('$loginUrl/refresh-token');

    final response = await _refreshTokenRequest(
      uri: uri,
      currentToken: currentSession.token ?? "",
    );

    if (_sessionValidityRule == null &&
        (jwtExpiration(response.token)?.isAfter(DateTime.now()) != true)) {
      throw const FormatException('The refreshed token has no valid expiry');
    }

    final updated = currentSession.copyWith(
      token: response.token,
      date: response.date,
      timeStamp: response.timeStamp,
    );

    if (identical(currentSession, getCurrentSession())) {
      await _persistSession(updated);
    }
  }

  static Future<void> _persistSession(IdentitySessionResponse session) async {
    await AppPreferences.global.setString(_sessionStorageKey, session.toJson());
    _session = session;
    _scheduleTokenRefresh();
  }

  static Future<bool> validateMinimumSessionRequirements(
    BuildContext context,
  ) async {
    final companyCode = getCompanyCode();
    if (companyCode.isEmpty) {
      await showBottomAlertKDialog(
        context,
        title: "Error",
        message: "No se ha encontrado la empresa configurada",
      );
      return false;
    }
    if (_minimumRequiredPermissions?.isNotEmpty == true) {
      final missingPermissions = _minimumRequiredPermissions!
          .where((p) => !SessionManagerSDK.checkPermissions([p]))
          .toList();

      if (missingPermissions.isNotEmpty) {
        await showBottomAlertKDialog(
          context,
          title: "Error de permisos",
          message:
              "Faltan los siguientes permisos para continuar:\n- ${missingPermissions.join('\n- ')}",
        );
        return false;
      }
    }
    if (_minimumRequiredServices?.isNotEmpty == true) {
      final (notFounds, ok) = SessionManagerSDK.checkDependencies(
        _minimumRequiredServices!,
      );
      if (!ok) {
        final notFoundServices = notFounds.join(', ');
        await showBottomAlertKDialog(
          context,
          title: "Error de servicios",
          message:
              "No se encontraron los siguientes servicios requeridos: [$notFoundServices]. No es posible continuar",
        );
        return false;
      }
    }
    return true;
  }
}

class _ApiErrorResponse implements Exception {
  final String _message;
  final int statusCode;
  _ApiErrorResponse(this._message, this.statusCode);
  @override
  String toString() => _message;
}

Future<RefreshTokenResponse> _refreshTokenRequest({
  required Uri uri,
  required String currentToken,
}) async {
  final client = http.Client();
  try {
    final response = await client.get(
      uri,
      headers: {
        "Content-Type": "application/json",
        'Authorization': currentToken
      },
    ).timeout(const Duration(seconds: 10));
    final decoded = json.decode(response.body);
    if ((response.statusCode / 100).truncate() != 2) {
      throw _ApiErrorResponse(
          decoded["message"] ?? 'Error desconocido en la API.',
          response.statusCode);
    }
    return RefreshTokenResponse.fromMap(decoded["data"]);
  } catch (e) {
    if (e is _ApiErrorResponse) rethrow;
    if (e.toString().contains('SocketException')) {
      throw Exception(
          'Error de conexión a Internet o con el servicio. Verifica tu conexión.');
    } else if (e.toString().contains('HttpException')) {
      throw Exception('Error en la solicitud HTTP. Comprueba la URL.');
    } else if (e.toString().contains('FormatException')) {
      throw Exception('Error de formato. La respuesta no es un JSON válido.');
    } else {
      throw Exception('Otro tipo de error. Comunícate con el soporte técnico.');
    }
  } finally {
    client.close();
  }
}

Future _postLoginRequest({
  required Uri uri,
  Object? payload = const {},
}) async {
  final client = http.Client();
  try {
    final response = await client.post(
      uri,
      body: jsonEncode(payload),
      headers: {"Content-Type": "application/json"},
    );
    final decoded = json.decode(response.body);
    if ((response.statusCode / 100).truncate() != 2) {
      throw _ApiErrorResponse(
          decoded["message"] ?? 'Error desconocido en la API.',
          response.statusCode);
    }
    return decoded["data"];
  } catch (e) {
    if (e is _ApiErrorResponse) rethrow;
    if (e.toString().contains('SocketException')) {
      throw Exception(
          'Error de conexión a Internet o con el servicio. Verifica tu conexión.');
    } else if (e.toString().contains('HttpException')) {
      throw Exception('Error en la solicitud HTTP. Comprueba la URL.');
    } else if (e.toString().contains('FormatException')) {
      throw Exception('Error de formato. La respuesta no es un JSON válido.');
    } else {
      throw Exception('Otro tipo de error. Comunícate con el soporte técnico.');
    }
  } finally {
    client.close();
  }
}
