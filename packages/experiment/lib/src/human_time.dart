const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// [at] as a person would write it, in local time:
/// `Thu 24 Dec 2026, 9:04 pm AEDT`.
String humanTime(DateTime at) {
  final t = at.toLocal();
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final minute = t.minute.toString().padLeft(2, '0');
  return '${_days[t.weekday - 1]} ${t.day} ${_months[t.month - 1]} ${t.year}, '
      '$hour:$minute ${t.hour < 12 ? 'am' : 'pm'} ${t.timeZoneName}';
}

/// [text] stamped with when it was said: `[Thu 24 Dec 2026, 9:04 pm AEDT] …`.
String dated(String text, DateTime at) => '[${humanTime(at)}] $text';
