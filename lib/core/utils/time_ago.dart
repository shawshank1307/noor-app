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
