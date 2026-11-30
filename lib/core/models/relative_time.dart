/// "Just now", "1h ago", "Yesterday", "3 days ago", "Last week"… for [t]
/// against [now] (default: the clock). "Never" for null.
String relativeTime(DateTime? t, {DateTime? now}) {
  if (t == null) return 'Never';
  final n = now ?? DateTime.now();
  final d = n.difference(t);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(t.year, t.month, t.day);
  final days = today.difference(day).inDays;
  if (days == 0) return '${d.inHours}h ago';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  if (days < 14) return 'Last week';
  if (days < 30) return '${days ~/ 7} weeks ago';
  if (days < 60) return 'Last month';
  return '${days ~/ 30} months ago';
}
