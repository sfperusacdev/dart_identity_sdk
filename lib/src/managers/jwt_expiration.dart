import 'dart:convert';

/// Reads the unverified expiry claim for local session scheduling only.
/// The server remains responsible for validating the signature.
DateTime? jwtExpiration(String? token) {
  if (token == null) return null;
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    if (payload is! Map || payload['exp'] is! int) return null;
    final seconds = payload['exp'] as int;
    if (seconds <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
  } catch (_) {
    return null;
  }
}
