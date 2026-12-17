import 'package:dart_identity_sdk/src/services/app_release_version.dart';
import 'package:dart_identity_sdk/src/services/app_update.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_identity_sdk/src/managers/application_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppRelease release(String version, {bool prerelease = false}) =>
    AppRelease.fromMap({
      'version': version,
      'prerelease': prerelease,
      'apk': {'name': 'app.apk'},
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.initialize();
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
