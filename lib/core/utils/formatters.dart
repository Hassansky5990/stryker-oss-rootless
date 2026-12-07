import 'package:intl/intl.dart';

String formatBytes(int bytes, {int precision = 1}) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(unit == 0 ? 0 : precision)} ${units[unit]}';
}

String formatTimestamp(DateTime time) {
  final now = DateTime.now();
  final difference = now.difference(time);
  if (difference.isNegative) return DateFormat('MMM d, HH:mm').format(time);
  if (difference.inMinutes < 1) return 'Just now';
  if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
  if (difference.inHours < 24) return '${difference.inHours}h ago';
  if (difference.inDays < 7) return '${difference.inDays}d ago';
  return DateFormat('MMM d, y HH:mm').format(time);
}

String formatDuration(int milliseconds) {
  if (milliseconds < 1000) return '${milliseconds}ms';
  final seconds = milliseconds / 1000;
  if (seconds < 60) return '${seconds.toStringAsFixed(seconds < 10 ? 2 : 1)}s';
  final minutes = seconds ~/ 60;
  final remaining = (seconds % 60).round();
  return '${minutes}m ${remaining}s';
}

String truncateOutput(String output, {int maxLength = 32000}) {
  if (output.length <= maxLength) return output;
  return '${output.substring(0, maxLength)}\n\n[Output truncated at $maxLength characters]';
}
