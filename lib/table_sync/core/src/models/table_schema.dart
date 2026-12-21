class TableSchema {
  final String tableName;
  final List<TableColumnSchema> columns;
  final List<String> primaryKeys;
  final List<String> indexes;
  final int startSync;
  final int? retentionDays;
  final bool readOnly;
  final bool writeOnly;
  final bool fullSync;

  const TableSchema({
    required this.tableName,
    required this.columns,
    this.primaryKeys = const [],
    this.indexes = const [],
    required this.startSync,
    this.retentionDays,
    this.readOnly = false,
    this.writeOnly = false,
    this.fullSync = false,
  });

  factory TableSchema.fromMap(Map<String, Object?> json) {
    final rawColumns = json['columns'] as Iterable? ?? const [];
    return TableSchema(
      tableName: json['table_name'] as String,
      columns: rawColumns
          .map((column) => TableColumnSchema.fromMap(
                Map<String, Object?>.from(column as Map),
              ))
          .toList(growable: false),
      primaryKeys: _readStrings(json['primary_keys']),
      indexes: _readStrings(json['indexes']),
      startSync: (json['start_sync'] as num?)?.toInt() ?? 0,
      retentionDays: (json['retention_days'] as num?)?.toInt(),
      readOnly: _readBool(json['read_only']),
      writeOnly: _readBool(json['write_only']),
      fullSync: _readBool(json['full_sync']),
    );
  }

  static List<String> _readStrings(Object? value) =>
      value == null ? const [] : List<String>.from(value as Iterable);

  static bool _readBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) return value == '1' || value.toLowerCase() == 'true';
    return false;
  }
}

class TableColumnSchema {
  final String name;
  final String type;
  final bool notNull;
  final bool readOnly;

  const TableColumnSchema({
    required this.name,
    required this.type,
    required this.notNull,
    this.readOnly = false,
  });

  factory TableColumnSchema.fromMap(Map<String, Object?> json) {
    return TableColumnSchema(
      name: json['name'] as String,
      type: json['type'] as String,
      notNull: TableSchema._readBool(json['not_null']),
      readOnly: TableSchema._readBool(json['read_only']),
    );
  }
}
