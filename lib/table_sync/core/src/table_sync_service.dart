import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common/utils/utils.dart' as sqlite;

import 'dependencies.dart';
import 'models/sync_info.dart';
import 'models/sync_request.dart';
import 'models/sync_response.dart';
import 'models/table_schema.dart';
import 'table_sync_group.dart';

const defaultTableSyncServiceID = 'com.sfperusac.tareoapp';

class TableSyncService {
  final String serviceID;
  final String pathPrefix;
  final Future<Database> Function() _getConnection;
  final SyncPost _post;
  final Future<bool> Function() _hasInternet;
  final TableSyncLogger _log;

  const TableSyncService({
    String? serviceID,
    this.pathPrefix = '',
    required Future<Database> Function() getConnection,
    required SyncPost post,
    required Future<bool> Function() hasInternet,
    DateTime Function() now = DateTime.now,
    TableSyncLogger logger = const TableSyncLogger(),
  })  : serviceID = serviceID ?? defaultTableSyncServiceID,
        _getConnection = getConnection,
        _post = post,
        _hasInternet = hasInternet,
        _log = logger;

  String _path(String endpoint) {
    final prefix = pathPrefix.replaceAll(RegExp(r'^/+|/+$'), '');
    return prefix.isEmpty ? endpoint : '/$prefix$endpoint';
  }

  Future<void> syncGroup(TableSyncGroup group,
      {bool checkConnectivity = true}) async {
    _log.printInfo([
      'TABLE_SYNC_SERVICE',
      'group started',
      'service=$serviceID',
      'tables=${group.tables.join(',')}',
    ]);
    if (checkConnectivity && !await _hasInternet()) {
      _log.printWarn(['TABLE_SYNC_SERVICE', 'group skipped', 'no internet']);
      throw StateError('No hay conexión a internet.');
    }

    await ensureSyncInfoTable();
    final schemas = await _syncTableSchemas(group.tables);

    final syncInfo = await _readSyncInfo();
    for (final tableName in group.tables) {
      _validateSqlIdentifier(tableName, 'table');
      _log.printInfo(['TABLE_SYNC_SERVICE', tableName, 'table requested']);
      final info = syncInfo[tableName];
      if (info == null) {
        _log.printError(['TABLE_SYNC_SERVICE', tableName, 'missing sync_info']);
        throw StateError(
          'No sync info found for table `$tableName`. The table was not initialized.',
        );
      }
      await _syncTable(tableName, info,
          schemas.firstWhere((schema) => schema.tableName == tableName));
    }
  }

  Future<void> ensureSyncInfoTable() async {
    final conn = await _getConnection();
    await conn.execute('''
      CREATE TABLE IF NOT EXISTS sync_info (
        table_name      VARCHAR(100) PRIMARY KEY,
        sync_at         INTEGER,
        retention_days  INTEGER,
        read_only       INTEGER DEFAULT 0,
        write_only      INTEGER DEFAULT 0
      );
    ''');
    await _ensureSyncInfoColumn(conn, 'write_only', 'INTEGER DEFAULT 0');
    await _ensureSyncInfoColumn(conn, 'full_sync', 'INTEGER DEFAULT 0');
    _log.printInfo(['TABLE_SYNC_SERVICE', 'sync_info ensured']);
  }

  Future<void> resyncTable(String tableName,
      {bool checkConnectivity = true}) async {
    _validateSqlIdentifier(tableName, 'table');
    if (checkConnectivity && !await _hasInternet()) {
      throw StateError('No hay conexión a internet.');
    }
    await ensureSyncInfoTable();
    final schemas =
        await _syncTableSchemas([tableName], resetTables: {tableName});
    final info = (await _readSyncInfo())[tableName]!;
    await _syncTable(tableName, info, schemas.single);
  }

  Future<void> syncTableSchemas(List<String> tables) async {
    await _syncTableSchemas(tables);
  }

  Future<List<TableSchema>> _syncTableSchemas(List<String> tables,
      {Set<String> resetTables = const {}}) async {
    for (final tableName in tables) {
      _validateSqlIdentifier(tableName, 'table');
    }

    _log.printInfo([
      'TABLE_SYNC_SERVICE',
      'metadata request',
      'tables=${tables.join(',')}',
    ]);
    final schemas = await _getTablesInfo(tables);
    final requestedTables = tables.toSet();
    final returnedTables = schemas.map((schema) => schema.tableName).toSet();
    if (returnedTables.length != schemas.length ||
        returnedTables.length != requestedTables.length ||
        !returnedTables.containsAll(requestedTables)) {
      throw StateError(
        'Table metadata response does not match the requested tables.',
      );
    }
    _log.printInfo([
      'TABLE_SYNC_SERVICE',
      'metadata received',
      'count=${schemas.length}',
    ]);
    final conn = await _getConnection();
    final schemaWatch = Stopwatch()..start();
    await conn.transaction((txn) async {
      final resets = {...resetTables};
      for (final schema in schemas) {
        if (!await _existsTable(txn, schema.tableName)) {
          resets.add(schema.tableName);
        }
        await _reconcileTableSchema(txn, schema);
      }
      await _saveSyncMetadata(txn, schemas, resets);
    });
    _log.printInfo({
      'metric': 'sync_schema',
      'sqlite_schema_phase_us': schemaWatch.elapsedMicroseconds,
    });
    return schemas;
  }

  Future<List<TableSchema>> _getTablesInfo(List<String> tables) async {
    final result = await _post(
      path: _path('/v2/sync_data/tabla_info'),
      payload: tables,
      serviceID: serviceID,
    );
    return List<TableSchema>.from(
      (result as Iterable).map(
        (json) => TableSchema.fromMap(Map<String, Object?>.from(json as Map)),
      ),
    );
  }

  Future<void> _reconcileTableSchema(
    Transaction txn,
    TableSchema schema,
  ) async {
    _validateSqlIdentifier(schema.tableName, 'table');
    _validateSchema(schema);
    _log.printInfo([
      'TABLE_SYNC_SERVICE',
      schema.tableName,
      'metadata',
      'columns=${schema.columns.length}',
      'readOnly=${schema.readOnly}',
      'writeOnly=${schema.writeOnly}',
      'retentionDays=${schema.retentionDays}',
    ]);

    if (!await _existsTable(txn, schema.tableName)) {
      _log.printInfo(
          ['TABLE_SYNC_SERVICE', schema.tableName, 'creating table']);
      await txn.execute(_createTableSql(schema));
    } else if (await _schemaDiffers(txn, schema)) {
      _log.printInfo(
          ['TABLE_SYNC_SERVICE', schema.tableName, 'rebuilding table']);
      await _rebuildTable(txn, schema);
    }

    await _reconcileIndexes(txn, schema);
    if (!schema.readOnly &&
        !schema.fullSync &&
        schema.columns.any((column) => column.name == 'deleted_at') &&
        !await _hasColumn(txn, schema.tableName, '_sync_pending')) {
      await txn.execute('ALTER TABLE ${schema.tableName} '
          'ADD COLUMN _sync_pending INTEGER NOT NULL DEFAULT 0');
    }
  }

  Future<void> _saveSyncMetadata(
    Transaction txn,
    List<TableSchema> schemas,
    Set<String> resetTables,
  ) async {
    for (final schema in schemas) {
      final existingInfo = await txn.query(
        'sync_info',
        where: 'table_name = ?',
        whereArgs: [schema.tableName],
        limit: 1,
      );
      if (existingInfo.isEmpty) {
        await txn.insert(
          'sync_info',
          SyncInfo(
            tableName: schema.tableName,
            syncAt: schema.startSync,
            retentionDays: schema.retentionDays,
            readOnly: schema.readOnly,
            writeOnly: schema.writeOnly,
            fullSync: schema.fullSync,
          ).toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } else {
        await txn.update(
          'sync_info',
          {
            'retention_days': schema.retentionDays,
            'read_only': schema.readOnly ? 1 : 0,
            'write_only': schema.writeOnly ? 1 : 0,
            'full_sync': schema.fullSync ? 1 : 0,
            if (resetTables.contains(schema.tableName) ||
                (SyncInfo.fromMap(existingInfo.single).writeOnly &&
                    !schema.writeOnly))
              'sync_at': schema.startSync,
          },
          where: 'table_name = ?',
          whereArgs: [schema.tableName],
        );
      }

      _log.printInfo(['table sync initialized:', schema.tableName]);
    }
  }

  Future<bool> _existsTable(DatabaseExecutor db, String tableName) async {
    final result = await db.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ? LIMIT 1",
      [tableName],
    );
    return result.isNotEmpty;
  }

  void _validateSchema(TableSchema schema) {
    if (schema.fullSync && schema.writeOnly) {
      throw StateError('FullSync cannot be write-only.');
    }
    if (schema.columns.isEmpty) {
      throw StateError('No columns received for table `${schema.tableName}`.');
    }
    final columnNames = <String>{};
    for (final column in schema.columns) {
      if (column.name.toLowerCase() == '_sync_pending') {
        throw StateError('_sync_pending is reserved for local metadata.');
      }
      _validateSqlIdentifier(column.name, 'column');
      if (!columnNames.add(column.name.toLowerCase())) {
        throw StateError(
          'Duplicate column `${column.name}` in `${schema.tableName}`.',
        );
      }
      if (!RegExp(r'^[A-Za-z][A-Za-z0-9_ ]*(\([0-9, ]+\))?$')
          .hasMatch(column.type.trim())) {
        throw StateError('Invalid SQL type `${column.type}`.');
      }
    }
    for (final key in schema.primaryKeys) {
      _validateSqlIdentifier(key, 'primary key');
      if (!columnNames.contains(key.toLowerCase())) {
        throw StateError(
          'Primary key `$key` is missing from `${schema.tableName}`.',
        );
      }
    }
    for (final index in schema.indexes) {
      _validateSqlIdentifier(index, 'index column');
      if (!columnNames.contains(index.toLowerCase())) {
        throw StateError(
            'Index column `$index` is missing from `${schema.tableName}`.');
      }
    }
  }

  String _createTableSql(TableSchema schema, {String? tableName}) {
    final name = tableName ?? schema.tableName;
    _validateSqlIdentifier(name, 'table');
    final definitions = schema.columns.map((column) {
      final notNull = column.notNull ? ' NOT NULL' : '';
      return '${column.name} ${column.type.trim().toUpperCase()}$notNull';
    }).toList();
    if (schema.primaryKeys.isNotEmpty) {
      definitions.add('PRIMARY KEY (${schema.primaryKeys.join(', ')})');
    }
    return 'CREATE TABLE $name (${definitions.join(', ')})';
  }

  Future<bool> _schemaDiffers(DatabaseExecutor db, TableSchema schema) async {
    final rows = await db.rawQuery('PRAGMA table_info(${schema.tableName})');
    if (rows.where((row) => row['name'] != '_sync_pending').length !=
        schema.columns.length) {
      return true;
    }
    final localColumns = {
      for (final row in rows) (row['name'] as String).toLowerCase(): row,
    };
    for (final column in schema.columns) {
      final local = localColumns[column.name.toLowerCase()];
      if (local == null) return true;
      final localType = (local['type'] as String? ?? '').trim().toUpperCase();
      if (localType != column.type.trim().toUpperCase()) return true;
      if ((local['notnull'] as int? ?? 0) != (column.notNull ? 1 : 0)) {
        return true;
      }
    }
    final localPrimaryKeys = rows
        .where((row) => (row['pk'] as int? ?? 0) > 0)
        .toList()
      ..sort((a, b) => (a['pk'] as int).compareTo(b['pk'] as int));
    final localKeys = localPrimaryKeys
        .map((row) => (row['name'] as String).toLowerCase())
        .toList();
    final remoteKeys =
        schema.primaryKeys.map((key) => key.toLowerCase()).toList();
    if (localKeys.length != remoteKeys.length) return true;
    for (var index = 0; index < localKeys.length; index++) {
      if (localKeys[index] != remoteKeys[index]) return true;
    }
    return false;
  }

  Future<void> _rebuildTable(Transaction txn, TableSchema schema) async {
    final temporaryName = '${schema.tableName}__sync_rebuild';
    _validateSqlIdentifier(temporaryName, 'temporary table');
    if (await _existsTable(txn, temporaryName)) {
      throw StateError('Temporary table `$temporaryName` already exists.');
    }

    final oldColumns =
        await txn.rawQuery('PRAGMA table_info(${schema.tableName})');
    final oldNames = oldColumns
        .map((column) => (column['name'] as String).toLowerCase())
        .toSet();
    final copyColumns = schema.columns
        .where((column) => oldNames.contains(column.name.toLowerCase()))
        .map((column) => column.name)
        .toList();

    await txn.execute(_createTableSql(schema, tableName: temporaryName));
    if (oldNames.contains('_sync_pending')) {
      await txn.execute('ALTER TABLE $temporaryName '
          'ADD COLUMN _sync_pending INTEGER NOT NULL DEFAULT 0');
      copyColumns.add('_sync_pending');
    }
    if (copyColumns.isNotEmpty) {
      final columns = copyColumns.join(', ');
      await txn.execute(
        'INSERT INTO $temporaryName ($columns) '
        'SELECT $columns FROM ${schema.tableName}',
      );
    }
    await txn.execute('DROP TABLE ${schema.tableName}');
    await txn.execute(
      'ALTER TABLE $temporaryName RENAME TO ${schema.tableName}',
    );
  }

  Future<void> _reconcileIndexes(
    DatabaseExecutor db,
    TableSchema schema,
  ) async {
    final prefix = 'idx_${schema.tableName}_';
    final expectedNames = schema.indexes
        .map((column) => '$prefix${column.toLowerCase()}')
        .toSet();
    final existing = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = ?",
      [schema.tableName],
    );
    for (final row in existing) {
      final name = row['name'] as String;
      if (name.startsWith(prefix) && !expectedNames.contains(name)) {
        await db.execute('DROP INDEX $name');
      }
    }
    for (final column in schema.indexes) {
      final indexName = '$prefix${column.toLowerCase()}';
      await db.execute(
        'CREATE INDEX IF NOT EXISTS $indexName '
        'ON ${schema.tableName} (${column.toLowerCase()})',
      );
    }
  }

  Future<void> _ensureSyncInfoColumn(
    Database conn,
    String columnName,
    String columnDefinition,
  ) async {
    final columns = await conn.rawQuery('PRAGMA table_info(sync_info)');
    final exists = columns.any((column) => column['name'] == columnName);
    if (!exists) {
      await conn.execute(
          'ALTER TABLE sync_info ADD COLUMN $columnName $columnDefinition');
    }
  }

  Future<Map<String, SyncInfo>> _readSyncInfo() async {
    final conn = await _getConnection();
    final info = await conn.query('sync_info');
    return {
      for (final item in info)
        SyncInfo.fromMap(item).tableName: SyncInfo.fromMap(item),
    };
  }

  Future<void> _syncTable(
      String tableName, SyncInfo info, TableSchema schema) async {
    final readWatch = Stopwatch()..start();
    final conn = await _getConnection();
    var localPayload = <Map<String, Object?>>[];
    final columns = await conn.rawQuery('PRAGMA table_info($tableName)');
    final booleanColumns = columns
        .where(
            (column) => (column['type'] as String).toLowerCase() == 'boolean')
        .map((column) => column['name'] as String)
        .toSet();
    final tracked = columns.any((column) => column['name'] == '_sync_pending');
    final editable = !info.readOnly &&
        !info.fullSync &&
        tracked &&
        columns.any((column) => column['name'] == 'deleted_at');
    final primaryKeys = columns
        .where((column) => (column['pk'] as int) > 0)
        .map((column) => column['name'] as String)
        .toList();
    final primaryKeyNames = primaryKeys.map((key) => key.toLowerCase()).toSet();
    final readOnlyColumns = schema.columns
        .where((column) => column.readOnly)
        .map((column) => column.name.toLowerCase())
        .where((name) => !primaryKeyNames.contains(name))
        .toSet();

    _log.printInfo([
      'TABLE_SYNC_SERVICE',
      tableName,
      'sync table started',
      'syncAt=${info.syncAt}',
      'readOnly=${info.readOnly}',
      'writeOnly=${info.writeOnly}',
    ]);

    if (editable) {
      localPayload = await conn.query(
        tableName,
        where: '_sync_pending > 0',
      );
    }
    _log.printInfo(
        ['TABLE_SYNC_SERVICE', tableName, 'to send', localPayload.length]);
    readWatch.stop();

    final serverResponse = await _querySyncServer(
      SyncPayloadRequest(
        tableName: tableName,
        syncAt: info.syncAt,
        payload:
            localPayload
                .map((row) => _uploadRow(row, booleanColumns, readOnlyColumns))
                .toList(),
      ),
    );
    if (serverResponse.identifiers.isEmpty ||
        serverResponse.identifiers.toSet().length != primaryKeys.length ||
        serverResponse.identifiers.length != primaryKeys.length ||
        !serverResponse.identifiers.toSet().containsAll(primaryKeys)) {
      throw StateError('Invalid identifiers for `$tableName`.');
    }
    final receivedKeys = <String>{};
    for (final row in serverResponse.payload) {
      if (row.containsKey('_sync_pending') ||
          primaryKeys.any((key) => row[key] == null)) {
        throw StateError('Invalid remote row for `$tableName`.');
      }
      final key = jsonEncode([
        for (final name in primaryKeys)
          switch (row[name]) {
            bool value => value ? 1 : 0,
            double value
                when value.isFinite && value == value.truncateToDouble() =>
              value.toInt(),
            double value when value.isFinite => value,
            String value when value.isNotEmpty => value,
            int value => value,
            _ => throw StateError('Invalid primary key for `$tableName`.'),
          },
      ]);
      if (!receivedKeys.add(key)) {
        throw StateError('Duplicate remote key for `$tableName`.');
      }
    }
    _log.printInfo([
      'TABLE_SYNC_SERVICE',
      tableName,
      'from server',
      serverResponse.payload.length,
      'identifiers=${serverResponse.identifiers.join(',')}',
    ]);

    final remotePayload = info.writeOnly
        ? <Map<String, Object?>>[]
        : serverResponse.payload.map(Map<String, Object?>.from).toList();

    final applyWatch = Stopwatch()..start();
    await conn.transaction((txn) async {
      if (info.fullSync) {
        await txn.delete(tableName,
            where: tracked ? '_sync_pending = 0' : null);
      }
      if (remotePayload.isNotEmpty) {
        await _saveRemotePayload(
            txn, tableName, serverResponse.identifiers, remotePayload,
            tracked: tracked);
      }
      final batch = txn.batch();
      for (final row in localPayload) {
        batch.update(
            tableName, {'_sync_pending': 0, 'sync_at': serverResponse.syncAt},
            where: '${primaryKeys.map((key) => '$key = ?').join(' AND ')} '
                'AND _sync_pending = ?',
            whereArgs: [
              ...primaryKeys.map((key) => row[key]),
              row['_sync_pending'],
            ]);
      }
      await batch.commit(noResult: true);
      if (!info.fullSync) {
        await _applyRetentionPolicy(txn, tableName, info, serverResponse.syncAt,
            tracked: tracked);
      }
      await _updateSyncInfo(txn, tableName, serverResponse.syncAt);
    });
    _log.printInfo({
      'metric': 'sync_table',
      'table': tableName,
      'sqlite_read_phase_us': readWatch.elapsedMicroseconds,
      'sqlite_apply_phase_us': applyWatch.elapsedMicroseconds,
      'uploaded_rows': localPayload.length,
      'downloaded_rows': remotePayload.length,
    });
    _log.printInfo([
      'TABLE_SYNC_SERVICE',
      tableName,
      'sync table finished',
      serverResponse.syncAt
    ]);
  }

  Future<SyncPayloadResponse> _querySyncServer(
      SyncPayloadRequest request) async {
    try {
      _log.printInfo([
        'TABLE_SYNC_SERVICE',
        request.tableName,
        'api sync request',
        'payload=${request.payload.length}',
      ]);
      final response = await _post(
        path: _path('/v1/sync_data/sync'),
        payload: request.toMap(),
        serviceID: serviceID,
      );
      return SyncPayloadResponse.fromMap(
        Map<String, Object?>.from(response as Map),
      );
    } catch (error) {
      _log.printError(['_querySyncServer', error.toString()]);
      rethrow;
    }
  }

  Future<void> _saveRemotePayload(
    DatabaseExecutor conn,
    String tableName,
    List<String> identifiers,
    List<Map<String, Object?>> payload, {
    required bool tracked,
  }) async {
    final countResult = await conn.rawQuery(
      'select count(*) from (select * from $tableName limit 1)',
    );
    final numRows = sqlite.firstIntValue(countResult) ?? 0;
    if (numRows == 0) {
      _log.printInfo(
          ['TABLE_SYNC_SERVICE', tableName, 'insert batch', payload.length]);
      await _insertBatch(conn, tableName, payload);
      return;
    }

    if (identifiers.isEmpty) {
      throw StateError('No identifiers received for table `$tableName`.');
    }
    for (final identifier in identifiers) {
      _validateSqlIdentifier(identifier, 'identifier');
    }

    for (final item in payload) {
      await _insertUpdate(conn, tableName, identifiers, item, tracked: tracked);
    }
    _log.printInfo(
        ['TABLE_SYNC_SERVICE', tableName, 'upsert finished', payload.length]);
  }

  Future<void> _updateSyncInfo(
      DatabaseExecutor conn, String tableName, int syncAt) async {
    await conn.update(
      'sync_info',
      {'sync_at': syncAt},
      where: 'table_name = ?',
      whereArgs: [tableName],
    );
  }

  Future<void> _applyRetentionPolicy(
    DatabaseExecutor conn,
    String tableName,
    SyncInfo info,
    int nowMillis, {
    required bool tracked,
  }) async {
    final retentionDays = info.retentionDays;
    if (retentionDays == null || retentionDays <= 0) return;
    if (!await _hasColumn(conn, tableName, 'sync_at')) return;

    final cutoff = nowMillis - Duration(days: retentionDays).inMilliseconds;
    final deleted = await conn.delete(
      tableName,
      where: 'sync_at < ?${tracked ? ' AND _sync_pending = 0' : ''}',
      whereArgs: [cutoff],
    );
    if (deleted > 0) {
      _log.printInfo(['RETENTION', tableName, 'deleted', deleted]);
    }
  }

  Future<bool> _hasColumn(
    DatabaseExecutor conn,
    String tableName,
    String columnName,
  ) async {
    _validateSqlIdentifier(tableName, 'table');
    _validateSqlIdentifier(columnName, 'column');
    final columns = await conn.rawQuery('PRAGMA table_info($tableName)');
    return columns.any((column) => column['name'] == columnName);
  }

  Future<void> _insertBatch(
    DatabaseExecutor conn,
    String tableName,
    List<Map<String, Object?>> data,
  ) async {
    final batch = conn.batch();
    for (final item in data) {
      batch.insert(tableName, _sanitizeMap(item));
    }
    await batch.commit(noResult: true);
  }

  Future<void> _insertUpdate(
    DatabaseExecutor conn,
    String tableName,
    List<String> identifiers,
    Map<String, Object?> data, {
    required bool tracked,
  }) async {
    final sanitizedData = _sanitizeMap(data);
    final where =
        identifiers.map((identifier) => '$identifier = ?').join(' and ');
    final whereArgs =
        identifiers.map((identifier) => sanitizedData[identifier]).toList();
    final existing =
        await conn.query(tableName, where: where, whereArgs: whereArgs);
    if (existing.isEmpty) {
      await conn.insert(
        tableName,
        sanitizedData,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await conn.update(
        tableName,
        sanitizedData,
        where: '$where${tracked ? ' AND _sync_pending = 0' : ''}',
        whereArgs: whereArgs,
      );
    }
  }

  Map<String, Object?> _sanitizeMap(Map<String, Object?> values) {
    return values.map((key, value) {
      if (value is bool) {
        return MapEntry(key, value ? 1 : 0);
      }

      return MapEntry(key, value);
    });
  }

  Map<String, Object?> _uploadRow(
      Map<String, Object?> row,
      Set<String> booleanColumns,
      Set<String> readOnlyColumns) {
    final result = Map<String, Object?>.from(row)
      ..remove('_sync_pending')
      ..removeWhere((name, _) => readOnlyColumns.contains(name.toLowerCase()));
    for (final column in booleanColumns) {
      final value = result[column];
      if (value == null || value is bool) continue;
      if (value != 0 && value != 1) {
        throw StateError('Invalid SQLite boolean in `$column`.');
      }
      result[column] = value == 1;
    }
    return result;
  }

  void _validateSqlIdentifier(String value, String label) {
    final validIdentifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
    if (!validIdentifier.hasMatch(value)) {
      throw ArgumentError('Invalid SQL $label: `$value`.');
    }
  }
}
