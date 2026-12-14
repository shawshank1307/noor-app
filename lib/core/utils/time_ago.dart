/// Formats a timestamp into a concise, human-friendly relative label.
String formatTimeAgo(DateTime timestamp, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(timestamp);

  if (diff.isNegative || diff.inSeconds < 45) {
    return 'Just now';
  }
  if (diff.inMinutes < 60) {
    return '${diff.inMinutes}m ago';
  }
  if (diff.inHours < 24) {
    return '${diff.inHours}h ago';
  }
  if (diff.inDays == 1) {
    return 'Yesterday';
  }
  if (diff.inDays < 7) {
    return '${diff.inDays}d ago';
  }
  final weeks = (diff.inDays / 7).floor();
  if (weeks < 5) {
    return '${weeks}w ago';
  }
  final months = (diff.inDays / 30).floor();
  return '${months < 1 ? 1 : months}mo ago';
}

/// Formats a calendar day bucket divider (`Today`, `Yesterday`, or `14 Dec`).
String formatDayDivider(DateTime date, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final today = DateTime(current.year, current.month, current.day);
  final day = DateTime(date.year, date.month, date.day);
  final diffDays = today.difference(day).inDays;

  if (diffDays <= 0) return 'Today';
  if (diffDays == 1) return 'Yesterday';

  const months = [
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
  final label = '${date.day} ${months[date.month - 1]}';
  if (date.year != current.year) {
    return '$label ${date.year}';
  }
  return label;
}

bool isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
