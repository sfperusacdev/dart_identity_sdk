import 'package:dart_identity_sdk/src/managers/application_preferences.dart';
import 'package:dart_identity_sdk/table_sync/table_sync_bloc.dart';
import 'package:dart_identity_sdk/table_sync/table_sync_config.dart';
import 'package:dart_identity_sdk/table_sync/table_sync_group.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('offline automatic groups share one cooldown instead of retrying',
      () async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.initialize();
    await AppPreferences.setUpDomain('test');
    var checks = 0;
    final bloc = TableSyncBloc(
      TableSyncConfig.fromGroups(groups: {
        'one': const TableSyncGroup(tables: ['one'], syncOnStart: true),
        'two': const TableSyncGroup(tables: ['two'], syncOnStart: true),
      }),
      hasInternet: () async {
        checks++;
        return false;
      },
    );
    addTearDown(bloc.close);

    await bloc.startConfiguredGroups();
    await bloc.startConfiguredGroups();
    expect(checks, 1);
  });
}
