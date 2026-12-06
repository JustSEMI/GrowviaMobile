import 'package:flutter/services.dart';

class PickedBackupFile {
  const PickedBackupFile({required this.name, required this.bytes});

  final String name;
  final List<int> bytes;
}

/// Jembatan opsional ke pemilih dokumen native Android untuk unggah berkas SQL/arsip.
class BackupImportBridge {
  const BackupImportBridge();

  static const MethodChannel _channel = MethodChannel(
    'com.growvia.mobile/backup_picker',
  );

  Future<PickedBackupFile?> pickBackupFile() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'pickBackupFile',
      );
      if (raw == null) return null;
      final name = raw['name'];
      final bytes = raw['bytes'];
      if (name is! String || name.trim().isEmpty || bytes is! List<int>) {
        return null;
      }
      return PickedBackupFile(name: name.trim(), bytes: bytes);
    } on MissingPluginException {
      return null;
    }
  }
}
