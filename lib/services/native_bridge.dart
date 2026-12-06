import 'package:flutter/services.dart';

class NativeBridge {
  static const MethodChannel _channel =
      MethodChannel('com.example.aura_launcher/native');

  static Future<bool> openHomeSettings() async {
    try {
      final res = await _channel.invokeMethod<bool>('openHomeSettings');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> launchAppByPackage(String packageName) async {
    try {
      final res = await _channel.invokeMethod<bool>(
        'launchApp',
        {'packageName': packageName},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String> getLatestNotificationSummary() async {
    try {
      final res = await _channel.invokeMethod<String>('getLatestNotification');
      return res ?? 'कोई नया नोटिफिकेशन नहीं मिला।';
    } catch (_) {
      return 'नोटिफिकेशन एक्सेस जांचें।';
    }
  }
}
