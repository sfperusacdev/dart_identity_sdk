import 'package:dart_identity_sdk/src/services/app_release_version.dart';
import 'package:dart_identity_sdk/src/services/app_update.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_identity_sdk/src/managers/application_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppRelease release(String version,
        {bool prerelease = false, bool notifyUpdate = false}) =>
    AppRelease.fromMap({
      'version': version,
      'prerelease': prerelease,
      'notify_update': notifyUpdate,
      'apk': {'name': 'app.apk'},
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.initialize();
  });

  test('missing or invalid notification field never enables an alert', () {
    for (final value in [null, false, 'true', 1]) {
      final item = AppRelease.fromMap({
        'version': 'v1.5.0',
        'prerelease': false,
        if (value != null) 'notify_update': value,
        'apk': {'name': 'app.apk'},
      });
      expect(item.notifyUpdate, isFalse);
    }
  });

  test('silent updates remain available manually without an alert', () {
    final latest = release('v1.5.2');
    final result = AppUpdateService.evaluateUpdates([latest], '1.4.0');
    expect(result.release, latest);
    expect(result.hasUpdate, isTrue);
    expect(result.shouldNotify, isFalse);
  });

  test('pending alert offers latest version independent of input order', () {
    final threshold = release('v1.5.0', notifyUpdate: true);
    final latest = release('v1.5.2');
    for (final items in [
      [latest, threshold],
      [threshold, latest],
    ]) {
      final result = AppUpdateService.evaluateUpdates(items, '1.4.0');
      expect(result.release, latest);
      expect(result.shouldNotify, isTrue);
      for (final installed in ['1.5.0', '1.5.1', '1.5.2', '1.6.0']) {
        expect(
          AppUpdateService.evaluateUpdates(items, installed).shouldNotify,
          isFalse,
        );
      }
    }
  });

  test('notification thresholds respect the saved preliminary channel',
      () async {
    final stable = release('v1.4.1');
    final beta = release('v1.5.0-beta.1', prerelease: true, notifyUpdate: true);
    final rc = release('v1.5.0-rc.1', prerelease: true);
    final items = [stable, beta, rc];
    final result = AppUpdateService.evaluateUpdates(items, '1.4.0');
    expect(result.release, stable);
    expect(result.shouldNotify, isFalse);
    await AppUpdateService.setIncludePrereleases(true);
    final enabled = AppUpdateService.evaluateUpdates(items, '1.4.0');
    expect(enabled.release, rc);
    expect(enabled.shouldNotify, isTrue);
    expect(
      AppUpdateService.evaluateUpdates(items, '1.5.0-beta.1').shouldNotify,
      isFalse,
    );
  });

  test('saved channel survives initialization and controls default selection',
      () async {
    final stable = release('v1.4.0');
    final beta = release('v1.5.0-beta.1', prerelease: true);
    final current = AppReleaseVersion.parse('1.3.0');
    expect(AppUpdateService.includePrereleases, isFalse);
    expect(AppUpdateService.selectUpdate([beta, stable], current), stable);

    await AppUpdateService.setIncludePrereleases(true);
    await AppPreferences.initialize();
    expect(AppUpdateService.includePrereleases, isTrue);
    expect(AppUpdateService.selectUpdate([beta, stable], current), beta);
    expect(
      AppUpdateService.selectUpdate(
        [beta, stable],
        current,
        includePrereleases: false,
      ),
      stable,
    );

    await AppUpdateService.setIncludePrereleases(false);
    await AppPreferences.initialize();
    expect(AppUpdateService.includePrereleases, isFalse);
    expect(AppUpdateService.selectUpdate([beta, stable], current), stable);
    expect(
      AppUpdateService.selectUpdate(
        [stable],
        AppReleaseVersion.parse('1.5.0-beta.1'),
      ),
      isNull,
    );
  });

  test('orders base, stage and sequence numerically', () {
    final ordered = [
      'v1.3.0',
      'v1.4.0-beta.2',
      'v1.4.0-beta.10',
      'v1.4.0-beta.99',
      'v1.4.0-rc.1',
      'v1.4.0-rc.2',
      'v1.4.0',
      'v1.5.0-beta.1',
      'v1.10.0',
      'v2.0.0',
    ];
    for (var i = 1; i < ordered.length; i++) {
      expect(
        AppReleaseVersion.parse(ordered[i - 1])
            .compareTo(AppReleaseVersion.parse(ordered[i])),
        lessThan(0),
      );
    }
  });

  test('ignores build number and normalizes tag prefix', () {
    expect(
      AppReleaseVersion.parse('v1.4.0')
          .compareTo(AppReleaseVersion.parse('1.4.0+103')),
      0,
    );
  });

  test('rejects an invalid installed version', () {
    for (final value in ['', '1.2', '01.2.0', '1.2.0-alpha.1', '1.2.0-rc.0']) {
      expect(() => AppReleaseVersion.parse(value), throwsFormatException);
    }
  });

  test('automatic selection ignores newer preliminaries', () {
    final stable = release('v1.4.0');
    final beta = release('v1.5.0-beta.1', prerelease: true);
    final current = AppReleaseVersion.parse('1.3.0');
    expect(AppUpdateService.selectUpdate([beta, stable], current), stable);
    expect(
      AppUpdateService.selectUpdate(
        [stable, beta],
        current,
        includePrereleases: true,
      ),
      beta,
    );
  });

  test('disabling preliminaries never downgrades and allows graduation', () {
    for (final installed in ['1.5.0-beta.1', '1.5.0-rc.1']) {
      final current = AppReleaseVersion.parse(installed);
      expect(
        AppUpdateService.selectUpdate([
          release('v1.4.0'),
          release('v1.5.0-rc.2', prerelease: true),
        ], current),
        isNull,
      );
      final stable = release('v1.5.0');
      expect(AppUpdateService.selectUpdate([stable], current), stable);
    }
  });

  test('does not offer equal versions', () {
    expect(
      AppUpdateService.selectUpdate(
        [release('v1.4.0')],
        AppReleaseVersion.parse('1.4.0+103'),
      ),
      isNull,
    );
  });
}
