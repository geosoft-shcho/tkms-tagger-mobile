/// 녹화 중 원본 조작 기록. 그 시각부터의 원본 상태를 담는다.
class SyncEvent {
  final int timeMs;
  final int positionMs;
  final bool isPlaying;
  final double rate;
  final int roiCount;

  const SyncEvent({
    required this.timeMs,
    required this.positionMs,
    required this.isPlaying,
    required this.rate,
    required this.roiCount,
  });

  /// 답변 재생 위치 [answerMs]에 원본이 있어야 할 위치
  static int sourcePositionAt(List<SyncEvent> events, int answerMs, {required int fallbackMs}) {
    final event = activeAt(events, answerMs);
    if (event == null) return fallbackMs;
    if (!event.isPlaying) return event.positionMs;
    return event.positionMs + ((answerMs - event.timeMs) * event.rate).round();
  }

  static SyncEvent? activeAt(List<SyncEvent> events, int answerMs) {
    SyncEvent? active = events.isEmpty ? null : events.first;
    for (final event in events) {
      if (event.timeMs > answerMs) break;
      active = event;
    }
    return active;
  }
}
