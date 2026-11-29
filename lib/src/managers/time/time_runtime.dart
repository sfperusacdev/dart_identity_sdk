import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'package:dart_identity_sdk/src/managers/time/time_reference.dart';
import 'package:dart_identity_sdk/src/managers/application_preferences.dart';
import 'package:dart_identity_sdk/src/managers/time/android_environment.dart';
import 'package:dart_identity_sdk/src/managers/time/reference_engine.dart';

// Internal SDK integration. Not exported by the manager or the package entrypoint.
class TimeRuntime {
  static final _observer = _TimeLifecycleObserver();
  static TimeReferenceEngine? _engine;
  static Timer? _timer;
  static int? _lastAttempt;
  static bool _background = true;
  static final _elapsed = Stopwatch()..start();

  static Future<void> initialize(TimeManagerConfig config) async {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(_observer);
    _engine?.dispose();
    await _engine?.finishStorage();
    _lastAttempt = null;
    _engine = TimeReferenceEngine(
        config, AppPreferences.global, androidTimeEnvironment());
    await _engine!.initialize();
    if (config.enabled && Platform.isAndroid) {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      _background = lifecycle != null && lifecycle != AppLifecycleState.resumed;
      WidgetsBinding.instance.addObserver(_observer);
      _timer = Timer.periodic(const Duration(minutes: 1), (_) => _improve());
      _improve();
    }
  }

  static TimeReferenceStatus get status =>
      _engine?.status ??
      const TimeReferenceStatus(quality: TimeReferenceQuality.unavailable);

  static DateTime now() {
    final engine = _engine;
    if (engine == null) throw StateError('Initialize TimeManagerSDK first');
    return engine.now();
  }

  static Future<TimeReferenceResult> synchronize() async {
    final engine = _engine;
    if (engine == null) throw StateError('Initialize TimeManagerSDK first');
    _lastAttempt = _elapsed.elapsedMilliseconds;
    return engine.synchronize();
  }

  static Future<void> clear() async {
    _timer?.cancel();
    await _engine?.clear();
  }

  static void _improve() {
    if (_background ||
        _engine == null ||
        status.quality == TimeReferenceQuality.valid) {
      return;
    }
    final elapsed = _elapsed.elapsedMilliseconds;
    if (_lastAttempt != null && elapsed - _lastAttempt! < 60000) return;
    unawaited(synchronize().catchError((Object e) => TimeReferenceResult(
        TimeReferenceStatus(
            quality: TimeReferenceQuality.unavailable,
            lastError: e.toString()))));
  }
}

class _TimeLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    TimeRuntime._background = state != AppLifecycleState.resumed;
    if (!TimeRuntime._background) TimeRuntime._improve();
  }
}
