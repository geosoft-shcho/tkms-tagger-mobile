/// 녹화 상태: 대기 → 준비 → 녹화 중 ⇄ 일시정지 → 저장 중 → 완료, 그리고 오류
enum RecordPhase {
  idle,
  preparing,
  recording,
  paused,
  saving,
  done,
  error;

  static const Map<RecordPhase, Set<RecordPhase>> _NEXT_PHASES_BY_PHASE = {
    idle: {preparing},
    preparing: {recording, error, idle},
    recording: {saving, paused},
    paused: {recording, saving},
    saving: {done, error},
    done: {idle, preparing},
    error: {idle, preparing},
  };

  bool canMoveTo(RecordPhase next) => _NEXT_PHASES_BY_PHASE[this]!.contains(next);

  /// 화면 이동, 파일 전환, 방향 전환을 막아야 하는 상태
  bool get isBusy => this == preparing || this == recording || this == paused || this == saving;
}
