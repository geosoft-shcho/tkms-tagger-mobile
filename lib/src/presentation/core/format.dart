/// `00:15`
String formatTime(int milliseconds) {
  final seconds = (milliseconds / 1000).round();
  return '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// `12.3MB`
String formatSize(int byteCount) {
  if (byteCount < 1024 * 1024) return '${(byteCount / 1024).ceil()}KB';
  return '${(byteCount / (1024 * 1024)).toStringAsFixed(1)}MB';
}

/// `12.29`. 올해가 아니면 `25.12.29`
String formatDate(DateTime date, DateTime now) {
  final day = '${date.month}.${date.day.toString().padLeft(2, '0')}';
  return date.year == now.year ? day : '${(date.year % 100).toString().padLeft(2, '0')}.$day';
}

/// `C → A → R`
String formatCaroOrder(String order) => order.split('').join(' → ');
