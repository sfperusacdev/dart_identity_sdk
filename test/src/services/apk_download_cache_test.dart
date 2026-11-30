import 'dart:io';

import 'package:dart_identity_sdk/src/services/apk_download_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory directory;
  late File apk;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('apk-cache-test-');
    apk = File(p.join(directory.path, 'release.apk'));
  });

  tearDown(() => directory.delete(recursive: true));

  test('legacy unknown-size files are not considered complete', () async {
    await apk.writeAsBytes([1, 2]);
    expect(await ApkDownloadCache.isComplete(apk, null), isFalse);
    expect(await ApkDownloadCache.isComplete(apk, 0), isFalse);
    expect(await ApkDownloadCache.isComplete(apk, 2), isTrue);
  });

  test('interrupted download is cleaned up and can be retried', () async {
    await expectLater(
      ApkDownloadCache.download(apk, null, (partial) async {
        await partial.writeAsBytes([1]);
        throw const SocketException('connection lost');
      }),
      throwsA(isA<SocketException>()),
    );
    expect(await apk.exists(), isFalse);
    expect(await directory.list().toList(), isEmpty);

    await ApkDownloadCache.download(apk, null, (partial) async {
      await partial.writeAsBytes([1, 2, 3]);
    });
    expect(await apk.readAsBytes(), [1, 2, 3]);
    expect(await ApkDownloadCache.isComplete(apk, null), isTrue);
    expect(await ApkDownloadCache.isComplete(apk, 0), isTrue);
    await apk.writeAsBytes([1]);
    expect(await ApkDownloadCache.isComplete(apk, null), isFalse);
  });

  test('final file is not visible while downloading', () async {
    await ApkDownloadCache.download(apk, 2, (partial) async {
      await partial.writeAsBytes([1]);
      expect(await ApkDownloadCache.isComplete(apk, 2), isFalse);
      await partial.writeAsBytes([2], mode: FileMode.append);
    });
    expect(await ApkDownloadCache.isComplete(apk, 2), isTrue);
  });

  for (final bytes in [
    <int>[],
    [1],
    [1, 2, 3]
  ]) {
    test('rejects incorrect length ${bytes.length}', () async {
      await expectLater(
        ApkDownloadCache.download(apk, 2, (partial) async {
          await partial.writeAsBytes(bytes);
        }),
        throwsA(isA<String>()),
      );
      expect(await apk.exists(), isFalse);
      expect(await directory.list().toList(), isEmpty);
    });
  }
}
