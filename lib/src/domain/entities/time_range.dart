/// 원본에서 보여줄 구간. 시작점은 항상 종료점보다 [MIN_LENGTH_MS] 이상 앞선다.
class TimeRange {
  static const int DEFAULT_LENGTH_MS = 12000;
  static const int MIN_LENGTH_MS = 1000;

  final int startMs;
  final int endMs;
  final int totalMs;

  const TimeRange._(this.startMs, this.endMs, this.totalMs);

  /// 구간을 정하지 않았을 때의 기본값. [fromMs]부터 12초
  factory TimeRange.initial({required int totalMs, int fromMs = 0}) {
    final start = _clamp(fromMs, 0, totalMs - MIN_LENGTH_MS);
    return TimeRange._(start, _clamp(start + DEFAULT_LENGTH_MS, start, totalMs), totalMs);
  }

  factory TimeRange.of(int startMs, int endMs, int totalMs) => TimeRange._(startMs, endMs, totalMs);

  /// `여기부터`. 종료점보다 뒤면 종료점을 함께 옮긴다.
  TimeRange startAt(int positionMs) {
    final start = _clamp(positionMs, 0, totalMs - MIN_LENGTH_MS);
    final end = endMs < start + MIN_LENGTH_MS ? _clamp(start + DEFAULT_LENGTH_MS, start, totalMs) : endMs;
    return TimeRange._(start, end, totalMs);
  }

  /// `여기까지`. 시작점보다 앞이면 시작점을 함께 옮긴다.
  TimeRange endAt(int positionMs) {
    final end = _clamp(positionMs, MIN_LENGTH_MS, totalMs);
    final start = startMs > end - MIN_LENGTH_MS ? _clamp(end - DEFAULT_LENGTH_MS, 0, end) : startMs;
    return TimeRange._(start, end, totalMs);
  }

  /// 손잡이를 끌 때는 반대쪽 손잡이를 넘지 못한다.
  TimeRange dragStart(int positionMs) =>
      TimeRange._(_clamp(positionMs, 0, endMs - MIN_LENGTH_MS), endMs, totalMs);

  TimeRange dragEnd(int positionMs) =>
      TimeRange._(startMs, _clamp(positionMs, startMs + MIN_LENGTH_MS, totalMs), totalMs);

  static int _clamp(int value, int low, int high) =>
      value < low || high < low ? low : (value > high ? high : value);
}
