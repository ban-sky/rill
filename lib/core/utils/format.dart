String formatDuration(Duration duration) {
  if (duration <= Duration.zero) return '--:--';
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

String formatTotalDuration(Duration duration) {
  if (duration <= Duration.zero) return '0 分钟';
  if (duration.inHours > 0) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    return '$hours 小时 $minutes 分钟';
  }
  final minutes = duration.inMinutes;
  return '$minutes 分钟';
}

String formatFilePath(String? path) {
  if (path == null || path.isEmpty) return '';
  final normalized = path.replaceAll('\\', '/');
  final parts = normalized.split('/');
  if (parts.length <= 2) return normalized;
  return '…/${parts.sublist(parts.length - 2).join('/')}';
}

String formatCount(int count) {
  if (count >= 10000) {
    final value = count / 10000;
    return '${value.toStringAsFixed(value >= 10 ? 0 : 1)} 万';
  }
  return '$count';
}

String formatBytes(int? bytes) {
  if (bytes == null || bytes <= 0) return '';
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(unit == 0 ? 0 : 1)} ${units[unit]}';
}

String formatDate(DateTime date) {
  final local = date.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

String formatRelativeTime(int timestampMs) {
  if (timestampMs <= 0) return '';
  final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
  final now = DateTime.now();
  final diff = now.difference(date);
  if (diff.inMinutes < 1) return '刚刚';
  if (diff.inHours < 1) return '${diff.inMinutes} 分钟前';
  if (diff.inDays < 1) return '${diff.inHours} 小时前';
  if (diff.inDays == 1) return '昨天';
  if (diff.inDays < 7) return '${diff.inDays} 天前';
  return formatDate(date);
}

String formatBitrate(int? bitrate) {
  if (bitrate == null || bitrate <= 0) return '';
  if (bitrate >= 1000) return '${(bitrate / 1000).toStringAsFixed(0)} Mbps';
  return '$bitrate kbps';
}
