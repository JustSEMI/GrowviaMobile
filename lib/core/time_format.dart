/// Selisih waktu Indonesia Barat (GMT+7) terhadap UTC.
const Duration gmtPlus7Offset = Duration(hours: 7);

/// Label zona waktu yang ditampilkan di antarmuka Growvia Mobile.
const String displayTimezoneLabel = 'GMT+7';

/// Mengubah [value] ke waktu GMT+7 menggunakan nilai field UTC-kompatibel
/// agar hasil tidak dipengaruhi zona waktu sistem perangkat.
DateTime toGmtPlus7(DateTime value) => value.toUtc().add(gmtPlus7Offset);

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// Format tanggal dan jam ringkas `dd/MM HH:mm` (opsional akhiran `GMT+7`).
String formatCompactStamp(DateTime value, {bool withZone = true}) {
  final t = toGmtPlus7(value);
  final base =
      '${_twoDigits(t.day)}/${_twoDigits(t.month)} ${_twoDigits(t.hour)}:${_twoDigits(t.minute)}';
  return withZone ? '$base $displayTimezoneLabel' : base;
}

/// Format jam ringkas `HH:mm GMT+7` untuk kartu metrik.
String formatClockStamp(DateTime value) {
  final t = toGmtPlus7(value);
  return '${_twoDigits(t.hour)}:${_twoDigits(t.minute)} $displayTimezoneLabel';
}

/// Format lengkap `yyyy-MM-dd HH:mm` (atau dengan `:ss`) berakhiran `GMT+7`.
String formatFullTimestamp(
  DateTime? value, {
  bool withSeconds = false,
  String fallback = 'Tidak tersedia ($displayTimezoneLabel)',
}) {
  if (value == null) return fallback;
  final t = toGmtPlus7(value);
  final sec = withSeconds ? ':${_twoDigits(t.second)}' : '';
  return '${t.year}-${_twoDigits(t.month)}-${_twoDigits(t.day)} '
      '${_twoDigits(t.hour)}:${_twoDigits(t.minute)}$sec $displayTimezoneLabel';
}

/// Parse string ISO-8601 dari API lalu format ke GMT+7; kembalikan [raw]
/// apa adanya bila tidak dapat diparse.
String? formatApiTimestamp(String? raw, {bool withSeconds = true}) {
  if (raw == null || raw.isEmpty) return raw;
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  return formatFullTimestamp(parsed, withSeconds: withSeconds);
}
