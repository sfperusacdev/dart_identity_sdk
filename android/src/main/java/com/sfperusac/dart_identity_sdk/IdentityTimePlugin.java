package com.sfperusac.dart_identity_sdk;

import android.content.Context;
import android.os.Build;
import android.provider.Settings;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodChannel;

public final class IdentityTimePlugin implements FlutterPlugin {
    private MethodChannel channel;

    @Override
    public void onAttachedToEngine(FlutterPluginBinding binding) {
        Context context = binding.getApplicationContext();
        channel = new MethodChannel(binding.getBinaryMessenger(), "dart_identity_sdk/time");
        channel.setMethodCallHandler((call, result) -> {
            if (!call.method.equals("bootId")) {
                result.notImplemented();
                return;
            }
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
                result.success(null);
                return;
            }
            try {
                int count = Settings.Global.getInt(
                    context.getContentResolver(), Settings.Global.BOOT_COUNT);
                result.success("android-boot-count:" + count);
            } catch (Settings.SettingNotFoundException | SecurityException error) {
                // The Dart layer falls back to conservative civil-clock recovery.
                result.success(null);
            }
        });
    }

    @Override
    public void onDetachedFromEngine(FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        channel = null;
    }
}
