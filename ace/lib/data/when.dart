/// Dates and times in plain words, in the device's time zone.
library;

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

DateTime? parseTime(Object? iso) {
  if (iso == null) return null;
  return DateTime.tryParse('$iso')?.toLocal();
}

String _two(int n) => n.toString().padLeft(2, '0');

String clock(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "Today 14:30", "Tomorrow 09:00", "Tue 9 Dec 14:30", "9 Dec 2027 14:30".
String when(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  if (_sameDay(t, today)) return 'Today ${clock(t)}';
  if (_sameDay(t, today.add(const Duration(days: 1)))) {
    return 'Tomorrow ${clock(t)}';
  }
  if (_sameDay(t, today.subtract(const Duration(days: 1)))) {
    return 'Yesterday ${clock(t)}';
  }
  final date = '${t.day} ${_months[t.month - 1]}';
  if (t.year != n.year) return '$date ${t.year} ${clock(t)}';
  return '${_days[t.weekday - 1]} $date ${clock(t)}';
}

/// "in 3 days", "in 2 h", "in 15 min", "5 min ago", "2 days ago".
String relative(DateTime t, {DateTime? now}) {
  final d = t.difference(now ?? DateTime.now());
  final future = !d.isNegative;
  final a = d.abs();
  final String span;
  if (a.inMinutes < 1) {
    return future ? 'in under a minute' : 'just now';
  } else if (a.inMinutes < 60) {
    span = '${a.inMinutes} min';
  } else if (a.inHours < 48) {
    span = '${a.inHours} h';
  } else {
    span = '${a.inDays} days';
  }
  return future ? 'in $span' : '$span ago';
}

/// A countdown: "1:04:09", "12:30", "0:05".
String countdown(Duration d) {
  if (d.isNegative) return '0:00';
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  return h > 0 ? '$h:${_two(m)}:${_two(s)}' : '$m:${_two(s)}';
}

/// "45 min", "1 h 30 min", "2 h".
String minutes(int total) {
  if (total < 60) return '$total min';
  final h = total ~/ 60, m = total % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

/// 3 → "3", 2.5 → "2.5".
String marks(Object? n) {
  final v = n is num ? n : num.tryParse('${n ?? 0}') ?? 0;
  return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}
