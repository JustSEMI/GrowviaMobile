import 'package:flutter/services.dart';

/// Jembatan opsional menuju saluran notifikasi lokal Android.
///
/// Mengembalikan nilai aman pada platform/test tanpa plugin channel.
class DeviceNotificationBridge {
  const DeviceNotificationBridge();

  static const MethodChannel _channel = MethodChannel(
    'com.growvia.mobile/notifications',
  );

  Future<bool> areNotificationsEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('areNotificationsEnabled') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('showNotification', {
            'id': id,
            'title': title,
            'body': body,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
