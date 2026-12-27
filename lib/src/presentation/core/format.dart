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
