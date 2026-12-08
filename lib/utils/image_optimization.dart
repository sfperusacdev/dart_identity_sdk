import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Creates a resized JPEG on Android and iOS.
///
/// Limits the longest side to [maxDimension], preserving proportions without
/// enlarging small images. [quality] must be between 1 and 100.
/// Corrects EXIF orientation and discards EXIF metadata.
///
/// The original is preserved. The caller owns the returned temporary file and
/// its parent directory and should delete them when no longer needed.
/// Throws if decoding or compression fails; never falls back to the original.
/// Resolution and quality do not guarantee a maximum file size.
Future<File> optimizeImage(
  File source, {
  int maxDimension = 1280,
  int quality = 75,
}) async {
  if (maxDimension <= 0) {
    throw ArgumentError.value(maxDimension, 'maxDimension', 'Must be positive');
  }
  if (quality < 1 || quality > 100) {
    throw RangeError.range(quality, 1, 100, 'quality');
  }
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    throw UnsupportedError('Image optimization requires Android or iOS');
  }

  final buffer = await ui.ImmutableBuffer.fromFilePath(source.absolute.path);
  late int width;
  late int height;
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final scale = math.min(
          1.0, maxDimension / math.max(descriptor.width, descriptor.height));
      width = math.max(1, (descriptor.width * scale).floor());
      height = math.max(1, (descriptor.height * scale).floor());
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }

  final temporary = await getTemporaryDirectory();
  final directory = await temporary.createTemp('image_optimization_');
  try {
    final result = await FlutterImageCompress.compressAndGetFile(
      source.absolute.path,
      p.join(directory.path, 'image.jpg'),
      minWidth: width,
      minHeight: height,
      quality: quality,
      format: CompressFormat.jpeg,
      autoCorrectionAngle: true,
      keepExif: false,
    );
    if (result == null) {
      throw StateError('Image compression produced no file');
    }
    final file = File(result.path);
    if (!await file.exists() || await file.length() == 0) {
      throw StateError('Image compression produced an empty file');
    }
    return file;
  } catch (_) {
    await directory.delete(recursive: true);
    rethrow;
  }
}
