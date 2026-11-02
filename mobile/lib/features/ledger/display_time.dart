/// Display-only conversion. Never use the device timezone for account snapshots.
/// Unsupported IANA zones are explicitly displayed in UTC, without guessing DST.
const _zones = {
  'Asia/Jakarta': (7, 'WIB'),
  'Asia/Pontianak': (7, 'WIB'),
  'Asia/Makassar': (8, 'WITA'),
  'Asia/Jayapura': (9, 'WIT'),
  'UTC': (0, 'UTC'),
  'Etc/UTC': (0, 'UTC'),
};

String ledgerDisplayZone(String timezone) => _zones[timezone]?.$2 ?? 'UTC';
bool ledgerZoneSupported(String timezone) => _zones.containsKey(timezone);

DateTime? ledgerLocalTime(String value, String timezone) {
  if (!RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(value)) return null;
  return DateTime.tryParse(
    value,
  )?.toUtc().add(Duration(hours: (_zones[timezone] ?? (0, 'UTC')).$1));
}

/// Calendar input uses the account zone, or the visibly disclosed UTC fallback.
String ledgerCalendarTimestamp(DateTime calendar, String timezone) =>
    DateTime.utc(
          calendar.year,
          calendar.month,
          calendar.day,
          calendar.hour,
          calendar.minute,
          calendar.second,
          calendar.millisecond,
          calendar.microsecond,
        )
        .subtract(Duration(hours: (_zones[timezone] ?? (0, 'UTC')).$1))
        .toIso8601String();

String formatLedgerTime(String? value, String timezone, {bool time = false}) {
  if (value == null || !RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(value)) {
    return 'Belum tersedia';
  }
  final instant = DateTime.tryParse(value);
  if (instant == null) return 'Belum tersedia';
  final zone = _zones[timezone] ?? (0, 'UTC');
  final local = instant.toUtc().add(Duration(hours: zone.$1));
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final date = '${local.day} ${months[local.month - 1]} ${local.year}';
  if (!time) return date;
  String two(int n) => n.toString().padLeft(2, '0');
  return '$date, ${two(local.hour)}.${two(local.minute)} ${zone.$2}';
}

String formatLedgerDay(String? value) {
  if (value == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    return 'Belum tersedia';
  }
  return formatLedgerTime('${value}T00:00:00Z', 'UTC');
}
