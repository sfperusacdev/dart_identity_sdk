import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dart_identity_sdk/utils/image_optimization.dart';
import 'package:dart_identity_sdk/utils/video_optimization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _ImageCompressor extends FlutterImageCompressPlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  int? width;
  int? height;
  bool fail = false;

  @override
  Future<XFile?> compressAndGetFile(
    String path,
    String targetPath, {
    int minWidth = 1920,
    int minHeight = 1080,
    int inSampleSize = 1,
    int quality = 95,
    int rotate = 0,
    bool autoCorrectionAngle = true,
    CompressFormat format = CompressFormat.jpeg,
    bool keepExif = false,
    int numberOfRetries = 5,
  }) async {
    width = minWidth;
    height = minHeight;
    expect(format, CompressFormat.jpeg);
    expect(autoCorrectionAngle, isTrue);
    expect(keepExif, isFalse);
    if (fail) return null;
    await File(targetPath).writeAsBytes([0xff, 0xd8, 0xff, 0xd9]);
    return XFile(targetPath);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const videoChannel = MethodChannel('video_compress');
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory directory;
  late File video;
  late _ImageCompressor compressor;
  final originalCompressor = FlutterImageCompressPlatform.instance;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    directory =
        await Directory.systemTemp.createTemp('media_optimization_test_');
    video =
        await File(p.join(directory.path, 'original.mov')).writeAsBytes([1]);
    compressor = _ImageCompressor();
    FlutterImageCompressPlatform.instance = compressor;
    messenger.setMockMethodCallHandler(
        pathChannel, (_) async => directory.path);
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(videoChannel, null);
    messenger.setMockMethodCallHandler(pathChannel, null);
    FlutterImageCompressPlatform.instance = originalCompressor;
    debugDefaultTargetPlatformOverride = null;
    await directory.delete(recursive: true);
  });

  Future<File> image(int width, int height) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xff00ff00), ui.BlendMode.src);
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = await File(p.join(directory.path, 'source.png'))
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
    picture.dispose();
    return file;
  }

  test('image resize preserves portrait and landscape proportions', () async {
    for (final dimensions in [(2000, 1000), (1000, 2000), (100, 50)]) {
      final source = await image(dimensions.$1, dimensions.$2);
      final original = await source.readAsBytes();
      final output = await optimizeImage(source);
      final expected = dimensions.$1 == 2000
          ? (1280, 640)
          : dimensions.$2 == 2000
              ? (640, 1280)
              : (100, 50);
      expect((compressor.width, compressor.height), expected);
      expect(output.path, isNot(source.path));
      expect(p.extension(output.path), '.jpg');
      expect(await source.readAsBytes(), original);
    }
  });

  test('image failure removes temporary output directory', () async {
    final source = await image(10, 10);
    compressor.fail = true;
    await expectLater(optimizeImage(source), throwsStateError);
    expect(await directory.list().where((e) => e is Directory).length, 0);
    expect(await source.exists(), isTrue);
  });

  test('rejects invalid image options', () async {
    await expectLater(
      optimizeImage(video, maxDimension: 0),
      throwsArgumentError,
    );
    await expectLater(
      optimizeImage(video, quality: 101),
      throwsRangeError,
    );
  });

  test('video returns separate output and preserves original', () async {
    final output =
        await File(p.join(directory.path, 'output.mp4')).writeAsBytes([2]);
    messenger.setMockMethodCallHandler(videoChannel, (call) async {
      expect(call.method, 'compressVideo');
      expect(call.arguments['deleteOrigin'], isFalse);
      expect(call.arguments['includeAudio'], isTrue);
      return jsonEncode({'path': output.path, 'isCancel': false});
    });
    expect((await optimizeVideo(video)).path, output.path);
    expect(await video.readAsBytes(), [1]);
  });

  test('video failure never returns the original and permits retry', () async {
    messenger.setMockMethodCallHandler(videoChannel, (_) async => null);
    await expectLater(optimizeVideo(video), throwsStateError);
    messenger.setMockMethodCallHandler(
      videoChannel,
      (_) async => jsonEncode({'path': video.path, 'isCancel': false}),
    );
    await expectLater(optimizeVideo(video), throwsStateError);
    expect(await video.exists(), isTrue);
  });

  test('video rejects concurrency and surfaces cancellation', () async {
    final started = Completer<void>();
    final result = Completer<String>();
    messenger.setMockMethodCallHandler(videoChannel, (call) async {
      if (call.method == 'compressVideo') {
        started.complete();
        return result.future;
      }
      if (call.method == 'cancelCompression') {
        result.complete(jsonEncode({'path': video.path, 'isCancel': true}));
      }
      return null;
    });
    final operation = optimizeVideo(video);
    final cancelled = expectLater(
      operation,
      throwsA(isA<VideoOptimizationCancelledException>()),
    );
    await started.future;
    await expectLater(optimizeVideo(video), throwsStateError);
    await cancelVideoOptimization();
    await cancelled;
    expect(await video.exists(), isTrue);
  });
}
