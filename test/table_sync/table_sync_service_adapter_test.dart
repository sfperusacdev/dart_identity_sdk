import 'package:dart_identity_sdk/sqlite/connection.dart';
import 'package:dart_identity_sdk/table_sync/models/sync_info.dart';
import 'package:dart_identity_sdk/table_sync/table_sync_group.dart';
import 'package:dart_identity_sdk/table_sync/table_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:dart_identity_sdk/table_sync/core/table_sync_core.dart' as core;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('SDK adapter preserves legacy imports and shared model identity',
      () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    LiteConnection.setDatabaseConfig(LiteDatabaseConfig.memory());
    final db = await LiteConnection.connect('adapter-test');
    addTearDown(LiteConnection.closeIfConnected);

    const service = TableSyncService();
    expect(service.serviceID, defaultTableSyncServiceID);
    await service.ensureSyncInfoTable();
    await db.insert(
        'sync_info', const SyncInfo(tableName: 'items', syncAt: 123).toMap());
    await service.ensureSyncInfoTable();
    expect((await db.query('sync_info')).single['sync_at'], 123);
    const core.TableSyncGroup group = TableSyncGroup(tables: ['items']);
    const core.SyncInfo info = SyncInfo(tableName: 'items', syncAt: 123);
    expect(group.tables, ['items']);
    expect(info.syncAt, 123);
  });
}
