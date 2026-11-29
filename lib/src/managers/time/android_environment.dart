import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:system_clock/system_clock.dart';

import 'package:dart_identity_sdk/src/managers/licence_manager.dart';
import 'package:dart_identity_sdk/src/managers/time/reference_engine.dart';

TimeReferenceEnvironment androidTimeEnvironment() => TimeReferenceEnvironment(
      monotonicMilliseconds: () => SystemClock.elapsedRealtime().inMilliseconds,
      wallNow: DateTime.now,
      bootId: () async {
        try {
          final boot = await const MethodChannel('dart_identity_sdk/time')
              .invokeMethod<String>('bootId');
          if (boot != null && boot.isNotEmpty) return boot;
        } on MissingPluginException {
          // Older hosts may not yet have rebuilt the plugin registration.
        } on PlatformException {
          // Fall back only to another stable boot identifier, never uptime.
        }
        try {
          return (await File('/proc/sys/kernel/random/boot_id').readAsString())
              .trim();
        } on FileSystemException {
          return null;
        }
      },
      identityUrl: LicenceManagerSDK.identityUrl,
      client: http.Client.new,
      supported: () => Platform.isAndroid,
    );
