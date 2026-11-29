import 'dart:async';
import 'dart:convert';

import 'package:dart_identity_sdk/src/managers/time/time_manager.dart';
import 'package:dart_identity_sdk/src/managers/time/reference_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ClockFixture {
  int mono = 100000;
  int real = 1795921589000;
  int offset = 300000;
  String? boot = 'boot-1';
  int requests = 0;
  int lookups = 0;
  int processing = 0;
  int outgoing = 10;
  int incoming = 10;
  bool failing = false;
  bool supported = true;
  Future<http.Response> Function()? responseOverride;

  void advance(int milliseconds) {
    mono += milliseconds;
    real += milliseconds;
  }

  Future<http.Response> respond() async {
    advance(outgoing);
    final received = real;
    advance(processing);
    final sent = real;
    advance(incoming);
    return http.Response(
        jsonEncode({
          'type': 'success',
          'data': {'ReceivedAtMS': received, 'SentAtMS': sent},
        }),
        200);
  }

  TimeReferenceEnvironment get environment => TimeReferenceEnvironment(
        monotonicMilliseconds: () => mono,
        wallNow: () => DateTime.fromMillisecondsSinceEpoch(real + offset),
        bootId: () async => boot,
        identityUrl: () async {
          lookups++;
          return 'https://identity.example';
        },
        supported: () => supported,
        client: () => MockClient((request) async {
          requests++;
          expect(request.url.toString(), 'https://identity.example/time');
          if (failing) throw http.ClientException('offline');
          return responseOverride == null ? respond() : responseOverride!();
        }),
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ClockFixture clock;
  late SharedPreferences prefs;
  final engines = <TimeReferenceEngine>[];

  Future<TimeReferenceEngine> create({
    TimeManagerConfig config = const TimeManagerConfig(),
  }) async {
    final engine = TimeReferenceEngine(config, prefs, clock.environment);
    engines.add(engine);
    await engine.initialize();
    return engine;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    clock = ClockFixture();
  });
  tearDown(() {
    for (final engine in engines) {
      engine.dispose();
    }
    engines.clear();
  });

  for (final offset in [-300000, 0, 300000]) {
    test('corrects offset $offset; corroborates and reuses without HTTP',
        () async {
      clock.offset = offset;
      final engine = await create();
      final result = await engine.synchronize();
      expect(result.status.quality, TimeReferenceQuality.valid);
      expect(clock.requests, 2);
      expect(engine.now().millisecondsSinceEpoch, clock.real);
      expect(engine.now().isUtc, isTrue);
      clock.offset += 999999;
      clock.advance(1000);
      expect(engine.now().millisecondsSinceEpoch, clock.real);
      expect((await engine.synchronize()).queried, isFalse);
      expect(clock.requests, 2);
    });
  }

  test('disabled does not restore, resolve Identity or query', () async {
    await prefs.setString(TimeReferenceEngine.storageKey, 'corrupted');
    clock.supported = false;
    final engine =
        await create(config: const TimeManagerConfig(enabled: false));
    expect((await engine.synchronize()).status.quality,
        TimeReferenceQuality.disabled);
    expect(clock.requests, 0);
    expect(clock.lookups, 0);
    expect(engine.now().millisecondsSinceEpoch, clock.real + clock.offset);
    expect(prefs.getString(TimeReferenceEngine.storageKey), 'corrupted');
  });

  test('48-hour oscillator drift stays inside the declared 50 ppm assumption',
      () async {
    final engine = await create();
    await engine.synchronize();
    const elapsed = 48 * 60 * 60 * 1000;
    clock.real += elapsed;
    clock.mono += elapsed + (elapsed * .00004).round();
    final actualError =
        (engine.now().millisecondsSinceEpoch - clock.real).abs();
    expect(actualError, greaterThan(6000));
    expect(engine.status.uncertaintyMilliseconds, greaterThan(actualError));
    expect(engine.status.isAvailable, isTrue);
  });

  test('a worse candidate cannot overwrite a good persisted reference',
      () async {
    final engine = await create();
    await engine.synchronize();
    final saved = prefs.getString(TimeReferenceEngine.storageKey);
    clock.advance(3600000);
    clock.outgoing = 1000;
    clock.incoming = 1000;
    await engine.synchronize();
    expect(prefs.getString(TimeReferenceEngine.storageKey), saved);
    expect(engine.status.latencyMilliseconds, 20);
  });

  test('unknown boot continuity restores degraded, never as precise', () async {
    await (await create()).synchronize();
    clock.boot = null;
    clock.advance(1000);
    final restored = await create();
    expect(restored.now().millisecondsSinceEpoch, clock.real);
    expect(restored.status.uncertaintyMilliseconds, isNull);
    expect(restored.status.recovered, isTrue);
  });

  test('single valid sample works degraded and does not skip corroboration',
      () async {
    final engine =
        await create(config: const TimeManagerConfig(sampleCount: 1));
    expect((await engine.synchronize()).canContinue, isTrue);
    expect(engine.status.quality, TimeReferenceQuality.degraded);
    expect(engine.status.corroborated, isFalse);
    await engine.synchronize();
    expect(clock.requests, 2);
  });

  test('processing delay is subtracted; slow symmetric network is usable',
      () async {
    clock.processing = 2000;
    final engine = await create();
    expect((await engine.synchronize()).status.quality,
        TimeReferenceQuality.valid);
    expect(engine.now().millisecondsSinceEpoch, clock.real);
    clock.advance(3600000);
    clock.outgoing = 1000;
    clock.incoming = 1000;
    final before = engine.now().millisecondsSinceEpoch;
    await engine.synchronize();
    expect(engine.now().millisecondsSinceEpoch, greaterThan(before));
    expect(engine.status.uncertaintyMilliseconds, lessThan(1000));
  });

  test('initial high latency accepted with warning, not rejected', () async {
    clock.outgoing = 1000;
    clock.incoming = 1000;
    final engine = await create();
    expect((await engine.synchronize()).canContinue, isTrue);
    expect(engine.status.quality, TimeReferenceQuality.degraded);
    expect(clock.requests, 5);
    expect(engine.now().millisecondsSinceEpoch, clock.real);
  });

  test('asymmetric delay is contained by reported estimate, not hidden',
      () async {
    clock.outgoing = 90;
    clock.incoming = 10;
    final engine = await create();
    await engine.synchronize();
    final error = (engine.now().millisecondsSinceEpoch - clock.real).abs();
    expect(error, 40);
    expect(engine.status.uncertaintyMilliseconds, greaterThanOrEqualTo(error));
  });

  for (final hours in [12, 24, 48]) {
    test(
        '$hours hours offline: same boot restore uses monotonic including suspension',
        () async {
      final first = await create();
      await first.synchronize();
      clock.advance(Duration(hours: hours).inMilliseconds);
      clock.offset += 3600000; // Manual civil-clock change in the same boot.
      final restored = await create();
      expect(restored.now().millisecondsSinceEpoch, clock.real);
      expect(restored.status.recovered, isFalse);
      clock.failing = true;
      expect((await restored.synchronize()).canContinue, isTrue);
      expect(restored.now().millisecondsSinceEpoch, clock.real);
    });
    test('$hours hours offline: reboot reconstructs with civil continuity',
        () async {
      final first = await create();
      await first.synchronize();
      clock.advance(Duration(hours: hours).inMilliseconds);
      clock.boot = 'boot-2';
      clock.mono = 100;
      final restored = await create();
      expect(restored.now().millisecondsSinceEpoch, clock.real);
      expect(restored.status.recovered, isTrue);
      expect(restored.status.uncertaintyMilliseconds, isNull);
      expect(restored.status.quality, TimeReferenceQuality.degraded);
      await restored.synchronize();
      expect(restored.status.quality, TimeReferenceQuality.valid);
    });
  }

  test('clock slew survives another process and never steps backwards',
      () async {
    final first = await create();
    await first.synchronize();
    clock.boot = 'boot-2';
    clock.mono = 100;
    clock.offset += 1000; // Exercise recovery error and subsequent correction.
    final restored = await create();
    final before = restored.now().millisecondsSinceEpoch;
    await restored.synchronize();
    expect(restored.now().millisecondsSinceEpoch, greaterThanOrEqualTo(before));
    expect(restored.status.correcting, isTrue);
    expect(restored.status.uncertaintyMilliseconds, greaterThan(900));
    clock.advance(1000);
    final inProgress = restored.now().millisecondsSinceEpoch;
    final reopened = await create();
    expect(reopened.now().millisecondsSinceEpoch, inProgress);
    clock.advance(20000);
    expect(reopened.now().millisecondsSinceEpoch, clock.real);
    expect(reopened.status.correcting, isFalse);
  });

  test('slew survives a reboot with continuous civil clock', () async {
    await (await create()).synchronize();
    clock.boot = 'boot-2';
    clock.mono = 100;
    clock.offset += 1000;
    final correcting = await create();
    await correcting.synchronize();
    clock.advance(1000);
    final expected = correcting.now().millisecondsSinceEpoch;
    clock.boot = 'boot-3';
    clock.mono = 10;
    final recovered = await create();
    expect(recovered.now().millisecondsSinceEpoch, expected);
    expect(recovered.status.correcting, isTrue);
    clock.advance(20000);
    expect(recovered.now().millisecondsSinceEpoch, clock.real);
  });

  test('clear rejects late HTTP response and does not repopulate storage',
      () async {
    final response = Completer<http.Response>();
    final entered = Completer<void>();
    clock.responseOverride = () {
      entered.complete();
      return response.future;
    };
    final engine = await create();
    final pending = engine.synchronize();
    await entered.future;
    await engine.clear();
    response.complete(await clock.respond());
    await pending;
    expect(engine.status.isAvailable, isFalse);
    expect(prefs.containsKey(TimeReferenceEngine.storageKey), isFalse);
  });

  test('concurrent callers share one acquisition', () async {
    final engine = await create();
    final a = engine.synchronize();
    final b = engine.synchronize();
    expect(identical(a, b), isTrue);
    await Future.wait([a, b]);
    expect(clock.requests, 2);
  });

  test('incompatible samples never become a corroborated reference', () async {
    clock.responseOverride = () async {
      final delta = clock.requests * 10000;
      return http.Response(
          jsonEncode({
            'type': 'success',
            'data': {
              'ReceivedAtMS': clock.real + delta,
              'SentAtMS': clock.real + delta
            }
          }),
          200);
    };
    final engine = await create();
    expect((await engine.synchronize()).canContinue, isFalse);
  });

  test('invalid JSON, old endpoint and missing samples block without reference',
      () async {
    clock.responseOverride =
        () async => http.Response('{"data":{"Unixmill":1}}', 200);
    final engine = await create();
    expect((await engine.synchronize()).canContinue, isFalse);
    expect(engine.now, throwsStateError);
  });

  test('civil clock jump during measurement invalidates sample', () async {
    clock.responseOverride = () async {
      final response = await clock.respond();
      clock.offset += 10000;
      return response;
    };
    final engine = await create();
    expect((await engine.synchronize()).canContinue, isFalse);
  });

  test('invalid saved reference and negative elapsed time are not recovered',
      () async {
    await (await create()).synchronize();
    clock.boot = 'different';
    clock.real -= 86400000;
    final restored = await create();
    expect(restored.status.isAvailable, isFalse);
    await prefs.setString(TimeReferenceEngine.storageKey, '{}');
    expect((await create()).status.isAvailable, isFalse);
  });

  test('timeout is bounded and failure does not erase saved reference',
      () async {
    final engine = await create(
        config: const TimeManagerConfig(
            acquisitionTimeout: Duration(milliseconds: 40)));
    await engine.synchronize();
    final saved = prefs.getString(TimeReferenceEngine.storageKey);
    clock.advance(3600000);
    clock.responseOverride = () => Completer<http.Response>().future;
    final result = await engine.synchronize();
    expect(result.canContinue, isTrue);
    expect(result.status.lastError, isNotNull);
    expect(prefs.getString(TimeReferenceEngine.storageKey), saved);
  });
}
