import 'package:flutter_test/flutter_test.dart';
import 'package:growvia_mobile/core/time_format.dart';

void main() {
  test('converts UTC timestamps including midnight date rollover to GMT+7', () {
    final lateUtc = DateTime.utc(2026, 12, 4, 21, 15, 30);

    expect(formatCompactStamp(lateUtc), '05/12 04:15 GMT+7');
    expect(formatCompactStamp(lateUtc, withZone: false), '05/12 04:15');
    expect(formatClockStamp(lateUtc), '04:15 GMT+7');
    expect(formatFullTimestamp(lateUtc), '2026-12-05 04:15 GMT+7');
    expect(
      formatFullTimestamp(lateUtc, withSeconds: true),
      '2026-12-05 04:15:30 GMT+7',
    );
  });

  test('converts non-UTC zoned timestamps accurately to GMT+7', () {
    final z = DateTime.parse('2026-09-17T08:30:00+07:00');
    expect(formatFullTimestamp(z), '2026-09-17 08:30 GMT+7');
    expect(formatCompactStamp(DateTime.utc(2026, 12, 5, 3, 23)), '05/12 10:23 GMT+7');
  });

  test('handles null DateTime and raw API timestamp fallbacks', () {
    expect(formatFullTimestamp(null), 'Tidak tersedia (GMT+7)');
    expect(formatApiTimestamp(null), isNull);
    expect(formatApiTimestamp(''), '');
    expect(formatApiTimestamp('not-a-date'), 'not-a-date');
    expect(
      formatApiTimestamp('2026-11-12T06:30:00+00:00'),
      '2026-11-12 13:30:00 GMT+7',
    );
  });
}
