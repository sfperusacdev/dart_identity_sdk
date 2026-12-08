import 'package:dart_identity_sdk/sqlite/connection.dart';
import 'package:dart_identity_sdk/src/bases/services.dart';
import 'package:dart_identity_sdk/src/logs/log.dart';
import 'package:dart_identity_sdk/utils/internet.dart';
import 'package:sqflite/sqflite.dart';
import 'package:dart_identity_sdk/table_sync/core/table_sync_core.dart' as core;

export 'package:dart_identity_sdk/table_sync/core/table_sync_core.dart'
    show defaultTableSyncServiceID;

class TableSyncService extends core.TableSyncService {
  const TableSyncService({super.serviceID, super.pathPrefix})
      : super(
          getConnection: _getConnection,
          post: _post,
          hasInternet: InternetService.hasInternet,
          logger: const core.TableSyncLogger(
            printInfo: LOG.printInfo,
            printWarn: LOG.printWarn,
            printError: LOG.printError,
          ),
        );

  static Future<Database> _getConnection() async {
    final (connection, _) = await LiteConnection.getConnectionWithStatus();
    return connection;
  }

  static Future<Object?> _post({
    required String path,
    required Object? payload,
    required String serviceID,
  }) =>
      ApiService.post(path: path, payload: payload, serviceID: serviceID);
}
