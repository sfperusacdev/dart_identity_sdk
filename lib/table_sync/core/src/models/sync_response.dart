class SyncPayloadResponse {
  final int syncAt;
  final List<String> identifiers;
  final List<Map<String, Object?>> payload;

  const SyncPayloadResponse({
    this.syncAt = 0,
    this.identifiers = const [],
    this.payload = const [],
  });

  factory SyncPayloadResponse.fromMap(Map<String, Object?> json) {
    if (json['sync_at'] is! int ||
        (json['sync_at'] as int) < 0 ||
        json['identifiers'] is! List ||
        !json.containsKey('payload') ||
        (json['payload'] != null && json['payload'] is! List)) {
      throw const FormatException('Invalid synchronization response.');
    }
    final identifiers = json['identifiers'] == null
        ? <String>[]
        : List<String>.from(json['identifiers'] as Iterable);
    final rawPayload = json['payload'];
    final payload = rawPayload == null
        ? <Map<String, Object?>>[]
        : List<Map<String, Object?>>.from(
            (rawPayload as Iterable).map(
              (item) => Map<String, Object?>.from(item as Map),
            ),
          );

    return SyncPayloadResponse(
      syncAt: json['sync_at'] as int,
      identifiers: identifiers,
      payload: payload,
    );
  }
}
