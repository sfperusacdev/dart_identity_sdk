import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dart_identity_sdk/src/managers/time/time_reference.dart';

// Internal injectable boundaries keep the estimator and lifecycle testable.
class TimeReferenceEnvironment {
  final int Function() monotonicMilliseconds;
  final DateTime Function() wallNow;
  final Future<String?> Function() bootId;
  final Future<String> Function() identityUrl;
  final http.Client Function() client;
  final bool Function() supported;

  TimeReferenceEnvironment({
    required this.monotonicMilliseconds,
    required this.wallNow,
    required this.bootId,
    required this.identityUrl,
    required this.client,
    required this.supported,
  });
}

class _Reference {
  final double epoch;
  final int mono;
  final int wall;
  final String? boot;
  final String source;
  final double? uncertainty;
  final double latency;
  final bool corroborated;
  final bool recovered;
  final double correction;
  final int acquiredMono;

  _Reference({
    required this.epoch,
    required this.mono,
    required this.wall,
    required this.boot,
    required this.source,
    required this.uncertainty,
    required this.latency,
    required this.corroborated,
    required this.recovered,
    required this.correction,
    required this.acquiredMono,
  });

  // 5% slew: output advances at 0.95x or 1.05x until it reaches the target.
  double applied(int now) =>
      correction.sign *
      math.min(correction.abs(), math.max(0, now - mono) * .05);
  double value(int now) => epoch + now - mono + applied(now);
  double remaining(int now) => correction - applied(now);
  // Conservative engineering assumption, not a hardware guarantee: 50 ppm.
  double? error(int now) => uncertainty == null
      ? null
      : uncertainty! + math.max(0, now - mono) * .00005 + remaining(now).abs();

  Map<String, Object?> toJson() => {
        'version': 1,
        'epoch': epoch,
        'mono': mono,
        'wall': wall,
        'boot': boot,
        'source': source,
        'uncertainty': uncertainty,
        'latency': latency,
        'corroborated': corroborated,
        'recovered': recovered,
        'correction': correction,
        'acquiredMono': acquiredMono,
      };

  factory _Reference.fromJson(Map<String, dynamic> data) {
    if (data['version'] != 1) {
      throw const FormatException('Unknown clock version');
    }
    final r = _Reference(
      epoch: (data['epoch'] as num).toDouble(),
      mono: data['mono'] as int,
      wall: data['wall'] as int,
      boot: data['boot'] as String?,
      source: data['source'] as String,
      uncertainty: (data['uncertainty'] as num?)?.toDouble(),
      latency: (data['latency'] as num).toDouble(),
      corroborated: data['corroborated'] as bool,
      recovered: data['recovered'] as bool,
      correction: (data['correction'] as num).toDouble(),
      acquiredMono: data['acquiredMono'] as int,
    );
    if (!r.epoch.isFinite ||
        !r.correction.isFinite ||
        r.mono < 0 ||
        r.acquiredMono < 0 ||
        r.acquiredMono > r.mono ||
        !r.latency.isFinite ||
        r.latency < 0 ||
        (r.uncertainty != null &&
            (!r.uncertainty!.isFinite || r.uncertainty! < 0))) {
      throw const FormatException('Invalid saved clock');
    }
    return r;
  }
}

class _Sample {
  final double epoch;
  final int mono;
  final double latency;
  final double uncertainty;
  _Sample(this.epoch, this.mono, this.latency) : uncertainty = latency / 2 + 2;
  double at(int time) => epoch + time - mono;
  bool compatible(_Sample other) =>
      (at(other.mono) - other.epoch).abs() <= uncertainty + other.uncertainty;
}

class TimeReferenceEngine {
  static const storageKey = 'dart_identity_sdk_time_reference';
  final TimeManagerConfig config;
  final SharedPreferences preferences;
  final TimeReferenceEnvironment environment;
  _Reference? _reference;
  String? _boot;
  String? _error;
  String? _source;
  int _generation = 0;
  Future<TimeReferenceResult>? _inFlight;
  http.Client? _client;
  Future<void> _storageQueue = Future.value();
  bool _disposed = false;
  bool _initialized = false;

  TimeReferenceEngine(this.config, this.preferences, this.environment) {
    if (config.sampleCount < 1 ||
        config.acquisitionTimeout <= Duration.zero ||
        config.highLatencyThreshold < Duration.zero ||
        config.targetUncertainty < Duration.zero) {
      throw ArgumentError('Invalid time reference configuration');
    }
  }

  Future<void> _store(Future<void> Function() action) {
    final task = _storageQueue.then((_) => action());
    _storageQueue = task.catchError((Object _) {});
    return task;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    if (!config.enabled) return;
    try {
      if (!environment.supported()) {
        throw UnsupportedError(
            'TimeManagerSDK currently supports Android only');
      }
      _boot = await environment.bootId();
      final raw = preferences.getString(storageKey);
      if (raw == null) return;
      final saved =
          _Reference.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final mono = environment.monotonicMilliseconds();
      if (_boot != null && _boot == saved.boot && mono >= saved.mono) {
        _reference = saved;
      } else {
        final wall = environment.wallNow().millisecondsSinceEpoch;
        final elapsed = wall - saved.wall;
        if (elapsed < 0) {
          throw const FormatException('System clock moved backwards');
        }
        final virtualMono = saved.mono + elapsed;
        _reference = _Reference(
          epoch: saved.value(virtualMono),
          mono: mono,
          wall: wall,
          boot: _boot,
          source: saved.source,
          uncertainty: null,
          latency: saved.latency,
          corroborated: false,
          recovered: true,
          correction: saved.remaining(virtualMono),
          acquiredMono: mono,
        );
        await _persist(_reference!);
      }
    } catch (e) {
      _reference = null;
      _error = 'Cannot restore time reference: $e';
    }
  }

  TimeReferenceStatus get status {
    if (!config.enabled) {
      return const TimeReferenceStatus(quality: TimeReferenceQuality.disabled);
    }
    final r = _reference;
    if (r == null) {
      return TimeReferenceStatus(
          quality: TimeReferenceQuality.unavailable, lastError: _error);
    }
    final mono = environment.monotonicMilliseconds();
    final error = r.error(mono);
    final good = error != null &&
        error <= config.targetUncertainty.inMilliseconds &&
        r.corroborated &&
        r.latency <= config.highLatencyThreshold.inMilliseconds &&
        _error == null;
    return TimeReferenceStatus(
      quality:
          good ? TimeReferenceQuality.valid : TimeReferenceQuality.degraded,
      uncertaintyMilliseconds: error,
      latencyMilliseconds: r.latency,
      age: r.recovered ? null : Duration(milliseconds: mono - r.acquiredMono),
      corroborated: r.corroborated,
      recovered: r.recovered,
      correcting: r.remaining(mono).abs() > .001,
      lastError: _error,
      source: r.source,
    );
  }

  DateTime now() {
    if (!config.enabled) return environment.wallNow().toUtc();
    final r = _reference;
    if (r == null || _disposed) throw StateError('No usable time reference');
    return DateTime.fromMillisecondsSinceEpoch(
        r.value(environment.monotonicMilliseconds()).round(),
        isUtc: true);
  }

  Future<void> _persist(_Reference reference) => _store(() async {
        if (!await preferences.setString(
            storageKey, jsonEncode(reference.toJson()))) {
          throw StateError('Could not persist time reference');
        }
      });

  Future<TimeReferenceResult> synchronize() {
    if (!config.enabled || _disposed) {
      return Future.value(TimeReferenceResult(status));
    }
    return _inFlight ??= _run().whenComplete(() => _inFlight = null);
  }

  Future<TimeReferenceResult> _run() async {
    final generation = _generation;
    final budget = Stopwatch()..start();
    var queried = false;
    final samples = <_Sample>[];
    Duration remaining() => config.acquisitionTimeout - budget.elapsed;
    void checkActive() {
      if (_disposed || generation != _generation) {
        throw StateError('Acquisition cancelled');
      }
    }

    try {
      if (!environment.supported()) throw UnsupportedError('Android required');
      final url = await environment.identityUrl().timeout(remaining());
      checkActive();
      final uri = Uri.parse(url).resolve('/time');
      if (!uri.hasAuthority || !['http', 'https'].contains(uri.scheme)) {
        throw const FormatException('Invalid Identity URL');
      }
      _source = uri.toString();
      if (_reference != null && _reference!.source != _source) {
        _reference = null;
      }
      if (status.quality == TimeReferenceQuality.valid) {
        return TimeReferenceResult(status);
      }
      final client = environment.client();
      _client = client;
      String? lastSampleError;
      for (var i = 0;
          i < config.sampleCount && remaining() > Duration.zero;
          i++) {
        checkActive();
        final t1 = environment.wallNow().millisecondsSinceEpoch;
        final m1 = environment.monotonicMilliseconds();
        try {
          queried = true;
          final timeout = Duration(
              milliseconds: math.min(5000, remaining().inMilliseconds));
          final response = await client.get(uri, headers: {
            'Cache-Control': 'no-cache',
          }).timeout(timeout);
          final m4 = environment.monotonicMilliseconds();
          final t4 = environment.wallNow().millisecondsSinceEpoch;
          checkActive();
          if (response.statusCode != 200) {
            throw HttpException('HTTP ${response.statusCode}');
          }
          final body = jsonDecode(response.body);
          if (body is! Map ||
              body['type'] != 'success' ||
              body['data'] is! Map) {
            throw const FormatException('Invalid time response');
          }
          final data = body['data'] as Map;
          final t2 = data['ReceivedAtMS'];
          final t3 = data['SentAtMS'];
          if (t2 is! int ||
              t3 is! int ||
              t3 < t2 ||
              t2 <= 0 ||
              ((t4 - t1) - (m4 - m1)).abs() > 10) {
            throw const FormatException(
                'Invalid timestamps or wall-clock jump');
          }
          final delay = (m4 - m1) - (t3 - t2);
          if (delay < -2) throw const FormatException('Negative network delay');
          final latency = math.max(0, delay).toDouble();
          samples.add(_Sample(t3 + latency / 2, m4, latency));
          final best = _select(samples);
          if (best != null &&
              _support(best, samples) >= 2 &&
              best.uncertainty <= config.targetUncertainty.inMilliseconds &&
              best.latency <= config.highLatencyThreshold.inMilliseconds) {
            break;
          }
        } catch (e) {
          checkActive();
          lastSampleError = e.toString();
        }
      }
      checkActive();
      final best = _select(samples);
      if (best == null) {
        throw StateError(lastSampleError ?? 'No consistent time samples');
      }
      final mono = environment.monotonicMilliseconds();
      final old = _reference;
      final oldError = old?.error(mono);
      final newError =
          best.uncertainty + math.max(0, mono - best.mono) * .00005;
      final target = best.at(mono);
      if (old != null && oldError != null) {
        final difference = (old.value(mono) - target).abs();
        if (difference > oldError + newError) {
          throw StateError('Time samples contradict the existing reference');
        }
        if (oldError <= newError && old.corroborated) {
          _error = null;
          return TimeReferenceResult(status, queried: queried);
        }
      }
      final value = old?.value(mono) ?? target;
      final reference = _Reference(
        epoch: value,
        mono: mono,
        wall: environment.wallNow().millisecondsSinceEpoch,
        boot: _boot,
        source: _source!,
        uncertainty: newError,
        latency: best.latency,
        corroborated: _support(best, samples) >= 2,
        recovered: false,
        correction: target - value,
        acquiredMono: mono,
      );
      await _persist(reference);
      checkActive();
      _reference = reference;
      _error = null;
    } catch (e) {
      if (generation == _generation && !_disposed) _error = e.toString();
    } finally {
      _client?.close();
      _client = null;
    }
    return TimeReferenceResult(status, queried: queried);
  }

  int _support(_Sample sample, List<_Sample> samples) =>
      samples.where(sample.compatible).length;

  _Sample? _select(List<_Sample> samples) {
    if (samples.isEmpty) return null;
    final sorted = [...samples]..sort((a, b) {
        final support = _support(b, samples).compareTo(_support(a, samples));
        return support != 0 ? support : a.latency.compareTo(b.latency);
      });
    if (samples.length > 1 &&
        _support(sorted.first, samples) <= samples.length ~/ 2) {
      return null;
    }
    return sorted.first;
  }

  Future<void> clear() async {
    _generation++;
    _client?.close();
    _reference = null;
    _error = null;
    await _store(() async {
      if (!await preferences.remove(storageKey)) {
        throw StateError('Cannot clear clock');
      }
    });
  }

  void dispose() {
    _disposed = true;
    _generation++;
    _client?.close();
  }

  Future<void> finishStorage() => _storageQueue;
}
