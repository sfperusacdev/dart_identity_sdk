library dart_identity_sdk;

export 'src/entities/empresa_app_perfile.dart';
export 'src/entities/entities.dart';
export 'src/entities/preferencia.dart';

export 'src/bases/exceptions.dart';
export 'src/bases/services.dart';
export 'src/bases/sound_service.dart';
export 'src/bases/storage/storer.dart';
export 'src/bases/storage/system_storage_manager.dart';

export 'src/managers/session_manager.dart';
export 'src/managers/application_preferences.dart';
export 'src/managers/licence_manager.dart';
export 'src/managers/device_info_manager.dart';
export 'src/managers/time/time_manager.dart'
    show
        TimeManagerSDK,
        TimeManagerConfig,
        TimeReferenceStatus,
        TimeReferenceQuality,
        TimeReferenceResult;

export 'src/services/empresa.dart';
export 'src/services/app_update.dart';
export 'src/services/login.dart';
export 'src/services/pb_perfiles.dart';

export 'src/logs/log.dart';
export 'src/router.dart';
export 'src/device_info.dart';
export 'table_sync/table_sync.dart';
export 'utils/image_optimization.dart';
export 'utils/video_optimization.dart';

import 'package:dart_identity_sdk/dart_identity_sdk.dart';
import 'package:dart_identity_sdk/kdialogs.dart';
import 'package:dart_identity_sdk/kdialogs/src/show_basic_options.dart';
import 'package:dart_identity_sdk/src/env/env.dart';
import 'package:dart_identity_sdk/sqlite/connection.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

bool _managerInited = false;
bool _soundInited = false;
bool _appInfoInited = false;

Future<bool> initializeIdentityDependencies({
  required String appID,
  required String appName,
  String? defaultServiceID,
  required int logPort,
  String envFileName = '.env', // asset
  SessionValidityEvaluator? sessionValidityRule,
  List<String> minimumRequiredServices = const [],
  List<String> minimumRequiredPermissions = const [],
  LiteDatabaseConfig? database,
  ApkInstaller? apkInstaller,
  TimeManagerConfig timeConfig = const TimeManagerConfig(),
}) async {
  if (envFileName.isNotEmpty) {
    try {
      await dotenv.load(fileName: envFileName);
    } catch (_) {}
  }
  if (database != null) LiteConnection.setDatabaseConfig(database);
  if (sessionValidityRule != null) {
    SessionManagerSDK.setSessionValidityRule(sessionValidityRule);
  }
  SessionManagerSDK.setMinimumRequiredPermissions(minimumRequiredPermissions);
  SessionManagerSDK.setMinimumRequiredServices(minimumRequiredServices);

  initKDialogStrings();
  await LOG.init(logPort: logPort);

  if (defaultServiceID != null) {
    ApiService.setDefaultServiceID(defaultServiceID);
  }
  EnvConfig.setApplicationID(appID, name: appName);
  AppUpdateService.setInstaller(apkInstaller);

  if (!_appInfoInited) {
    await ApplicationInfo.init();
    _appInfoInited = true;
  }
  if (!_managerInited) {
    var manager = SystemStorageManager();
    await AppPreferences.initialize();
    manager.setPreferencias(AppPreferences.global);
    _managerInited = true;
  }
  if (!_soundInited) {
    await SoundService.init();
    _soundInited = true;
  }
  try {
    await LicenceManagerSDK.init(
      SystemStorageManager().prefrences,
    ); // es probable que falle en versiones 8.1 de android
  } catch (e) {
    LOG.printError(e.toString());
  }

  await TimeManagerSDK.initialize(config: timeConfig);
  SessionManagerSDK.resumeSession();

  // Connects to the local database using the current session's company domain, if available
  if (SessionManagerSDK.hasValidSession()) {
    final session = SessionManagerSDK.getCurrentSession();
    final domain = session?.session?.company;

    if (domain != null) {
      try {
        await LiteConnection.connect(domain);
      } catch (e) {
        LOG.printError("Failed to connect to database: ${e.toString()}");
      }
    } else {
      LOG.printError("Session is missing company domain");
    }
  }
  return true;
}

const _selectedBranchKey = "x_selected_branch";

SelectOptionItem? getSelectedBranch() {
  final branches = SessionManagerSDK.findCompanyBranchs();
  final selectedValue = AppPreferences.private.getString(_selectedBranchKey);
  if (selectedValue != null) {
    final matches = branches.where(
      (branch) => branch.value == selectedValue,
    );

    return matches.firstOrNull;
  }
  return branches.firstOrNull;
}

Future<void> setSelectedBranch(String value) async {
  await AppPreferences.private.setString(_selectedBranchKey, value);
}
