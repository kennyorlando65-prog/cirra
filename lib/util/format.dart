import 'package:intl/intl.dart';

/// Formats a wall-clock DateTime (already offset to the location) as "4pm".
String hourLabel(DateTime local) {
  final h = local.hour;
  final suffix = h < 12 ? 'am' : 'pm';
  var h12 = h % 12;
  if (h12 == 0) h12 = 12;
  return '$h12$suffix';
}

/// "4:20pm"
String timeLabel(DateTime local) {
  final m = local.minute;
  if (m == 0) return hourLabel(local);
  final h = local.hour;
  final suffix = h < 12 ? 'am' : 'pm';
  var h12 = h % 12;
  if (h12 == 0) h12 = 12;
  return '$h12:${m.toString().padLeft(2, '0')}$suffix';
}

/// "Mon", "Tue" …
String weekdayShort(DateTime local) => DateFormat('EEE').format(local);

/// "Today" / "Tomorrow" / "Mon"
String dayLabel(DateTime local, DateTime nowLocal) {
  final a = DateTime(local.year, local.month, local.day);
  final b = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
  final diff = a.difference(b).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  return weekdayShort(local);
}

/// "updated 2m ago"
String updatedAgo(DateTime fetchedAtUtc) {
  final d = DateTime.now().toUtc().difference(fetchedAtUtc);
  if (d.inSeconds < 45) return 'updated just now';
  if (d.inMinutes < 60) return 'updated ${d.inMinutes}m ago';
  if (d.inHours < 24) return 'updated ${d.inHours}h ago';
  return 'updated ${d.inDays}d ago';
}

/// Rounds to a whole degree for display.
String degrees(double c, {required bool fahrenheit}) {
  final v = fahrenheit ? c * 9 / 5 + 32 : c;
  return '${v.round()}\u00b0';
}

/// Rounds to a whole degree, no symbol.
int degreesValue(double c, {required bool fahrenheit}) {
  final v = fahrenheit ? c * 9 / 5 + 32 : c;
  return v.round();
}

/// "12 km" from metres.
String visibilityLabel(double metres) {
  final km = metres / 1000;
  if (km >= 10) return '${km.round()} km';
  if (km >= 1) return '${km.toStringAsFixed(1)} km';
  return '${(metres / 100).round() * 100} m';
}

/// "NE" from degrees.
String windDirLabel(double deg) {
  const names = [
    'N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW',
  ];
  final i = (((deg % 360) / 45).round()) % 8;
  return names[i];
}
