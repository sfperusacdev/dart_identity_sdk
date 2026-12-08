import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:video_compress/video_compress.dart';

bool _videoOptimizationRunning = false;
bool _videoOptimizationCancelled = false;

/// Indicates that a video optimization was cancelled.
class VideoOptimizationCancelledException implements Exception {
  @override
  String toString() => 'Video optimization was cancelled';
}

/// Creates an MP4 using the native 720p preset on Android and iOS.
///
/// Preserves the original and includes audio. The native encoder chooses the
/// bitrate; the resulting size depends on the content and duration.
/// [onProgress] receives percentages from 0 to 100.
///
/// The caller owns the returned cache file and should delete it when no longer
/// needed.
/// Only one optimization can run at a time; concurrent calls throw [StateError].
/// Throws [VideoOptimizationCancelledException] when cancelled through
/// [cancelVideoOptimization]. Failures never return the original file.
Future<File> optimizeVideo(
  File source, {
  void Function(double progress)? onProgress,
}) async {
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    throw UnsupportedError('Video optimization requires Android or iOS');
  }
  if (_videoOptimizationRunning || VideoCompress.isCompressing) {
    throw StateError('A video optimization is already running');
  }
  _videoOptimizationRunning = true;
  _videoOptimizationCancelled = false;
  Subscription? subscription;
  try {
    if (!await source.exists()) {
      throw FileSystemException('Video does not exist', source.path);
    }
    if (_videoOptimizationCancelled) {
      throw VideoOptimizationCancelledException();
    }
    subscription = VideoCompress.compressProgress$.subscribe((progress) {
      if (!_videoOptimizationCancelled) {
        onProgress?.call(progress.clamp(0.0, 100.0).toDouble());
      }
    });
    final result = await VideoCompress.compressVideo(
      source.absolute.path,
      quality: VideoQuality.Res1280x720Quality,
      deleteOrigin: false,
      includeAudio: true,
      frameRate: 30,
    );
    final file = result?.file;
    if (_videoOptimizationCancelled || result?.isCancel == true) {
      if (file != null &&
          file.absolute.path != source.absolute.path &&
          await file.exists() &&
          !await FileSystemEntity.identical(file.path, source.path)) {
        await file.delete();
      }
      throw VideoOptimizationCancelledException();
    }
    if (file == null ||
        !await file.exists() ||
        file.absolute.path == source.absolute.path ||
        await FileSystemEntity.identical(file.path, source.path) ||
        await file.length() == 0) {
      throw StateError('Video compression produced no usable file');
    }
    return file;
  } finally {
    subscription?.unsubscribe();
    _videoOptimizationRunning = false;
    _videoOptimizationCancelled = false;
  }
}

/// Requests cancellation of the current [optimizeVideo] operation.
///
/// Does nothing when no SDK optimization is running. Await the optimization
/// future to finish before starting another one.
Future<void> cancelVideoOptimization() async {
  if (!_videoOptimizationRunning) return;
  _videoOptimizationCancelled = true;
  if (VideoCompress.isCompressing) {
    await VideoCompress.cancelCompression();
  }
}
