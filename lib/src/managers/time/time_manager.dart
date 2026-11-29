import 'package:dart_identity_sdk/src/managers/time/time_reference.dart';
import 'package:dart_identity_sdk/src/managers/time/time_runtime.dart';

export 'package:dart_identity_sdk/src/managers/time/time_reference.dart'
    show
        TimeManagerConfig,
        TimeReferenceStatus,
        TimeReferenceQuality,
        TimeReferenceResult;

class TimeManagerSDK {
  TimeManagerSDK._();

  static Future<void> initialize({
    TimeManagerConfig config = const TimeManagerConfig(),
  }) =>
      TimeRuntime.initialize(config);

  static TimeReferenceStatus get status => TimeRuntime.status;
  static bool get isAvailable => status.isAvailable;
  static DateTime now() => TimeRuntime.now();
  static int nowMilliseconds() => now().millisecondsSinceEpoch;
  static Future<TimeReferenceResult> synchronize() => TimeRuntime.synchronize();
  static Future<void> clear() => TimeRuntime.clear();
}
