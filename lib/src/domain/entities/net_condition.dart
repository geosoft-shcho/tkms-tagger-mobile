/// 앱 전체의 통신 상황. 앞에 있을수록 먼저 보여준다. [normal]은 아무것도 표시하지 않는다.
enum NetCondition {
  offline,
  serverUnreachable,
  rejected,
  expired,
  unstable,
  slow,
  recovering,
  normal;

  /// 서버에 닿을 수 없어 전송을 예약만 하는 상태
  bool get isBlocked => this == offline || this == serverUnreachable;

  bool get isWeak => this == unstable || this == slow;
}

/// 통신 상황을 정하는 입력과 판단 결과. 시각을 밖에서 받아 테스트할 수 있다.
class NetSnapshot {
  static const Duration OFFLINE_DELAY = Duration(seconds: 3);
  static const Duration MIN_HOLD = Duration(seconds: 5);
  static const Duration UNSTABLE_WINDOW = Duration(minutes: 5);
  static const Duration FAST_HOLD = Duration(minutes: 1);
  static const Duration RECOVERED_HOLD = Duration(milliseconds: 2500);
  static const Duration SLOW_RESPONSE = Duration(seconds: 3);
  static const int UNREACHABLE_PING_COUNT = 2;
  static const int UNSTABLE_RECONNECT_COUNT = 3;
  static const int SLOW_BYTES_PER_SECOND = 100 * 1024;
  static const int SPEED_SAMPLE_COUNT = 3;

  final NetCondition condition;
  final DateTime changedAt;
  final DateTime? disconnectedAt;
  final int failedPingCount;
  final List<DateTime> reconnectedTimes;
  final List<int> speeds;
  final bool isResponseSlow;
  final bool isSlow;
  final DateTime? fastSince;
  final DateTime? recoveredAt;
  final int pendingCount;
  final bool hasRejected;
  final bool hasExpired;

  const NetSnapshot({
    required this.changedAt,
    this.condition = NetCondition.normal,
    this.disconnectedAt,
    this.failedPingCount = 0,
    this.reconnectedTimes = const [],
    this.speeds = const [],
    this.isResponseSlow = false,
    this.isSlow = false,
    this.fastSince,
    this.recoveredAt,
    this.pendingCount = 0,
    this.hasRejected = false,
    this.hasExpired = false,
  });

  NetSnapshot onConnectivity({required bool isConnected, required DateTime at}) {
    if (!isConnected) return _copy(disconnectedAt: () => disconnectedAt ?? at).evaluate(at);
    if (disconnectedAt == null) return evaluate(at);
    return _copy(
      disconnectedAt: () => null,
      failedPingCount: 0,
      reconnectedTimes: [...reconnectedTimes, at],
      recoveredAt: () => condition == NetCondition.offline ? at : recoveredAt,
    ).evaluate(at);
  }

  /// [response]가 null이면 제때 응답하지 않은 것이다.
  NetSnapshot onPing({required Duration? response, required DateTime at}) {
    if (response == null) return _copy(failedPingCount: failedPingCount + 1).evaluate(at);
    return _copy(
      failedPingCount: 0,
      isResponseSlow: response > SLOW_RESPONSE,
      recoveredAt: () => condition == NetCondition.serverUnreachable ? at : recoveredAt,
    ).evaluate(at);
  }

  NetSnapshot onUploadSpeed({required int bytesPerSecond, required DateTime at}) {
    final next = [...speeds, bytesPerSecond];
    return _copy(
      speeds: next.length > SPEED_SAMPLE_COUNT ? next.sublist(next.length - SPEED_SAMPLE_COUNT) : next,
    ).evaluate(at);
  }

  NetSnapshot onUploads({
    required int pendingCount,
    required bool hasRejected,
    required bool hasExpired,
    required DateTime at,
  }) =>
      _copy(pendingCount: pendingCount, hasRejected: hasRejected, hasExpired: hasExpired).evaluate(at);

  /// 시간이 흐른 것만으로 바뀌는 상황을 다시 판단한다.
  NetSnapshot evaluate(DateTime now) {
    final recentReconnects = [
      for (final time in reconnectedTimes)
        if (now.difference(time) < UNSTABLE_WINDOW) time,
    ];
    final hasSlowSpeed = speeds.length == SPEED_SAMPLE_COUNT &&
        speeds.reduce((a, b) => a + b) / SPEED_SAMPLE_COUNT < SLOW_BYTES_PER_SECOND;
    final isSlowNow = isResponseSlow || hasSlowSpeed;
    final nextFastSince = isSlowNow ? null : (fastSince ?? now);
    final staysSlow = isSlowNow || (isSlow && now.difference(nextFastSince!) < FAST_HOLD);
    final isRecovered = recoveredAt != null &&
        pendingCount == 0 &&
        now.difference(recoveredAt!) >= RECOVERED_HOLD;
    final next = _copy(
      reconnectedTimes: recentReconnects,
      isSlow: staysSlow,
      fastSince: () => nextFastSince,
      recoveredAt: () => isRecovered ? null : recoveredAt,
    );
    final candidate = next._judge(now);
    if (candidate == condition || _isHeld(candidate, now)) return next;
    return next._copy(condition: candidate, changedAt: now);
  }

  NetCondition _judge(DateTime now) {
    if (disconnectedAt != null && now.difference(disconnectedAt!) >= OFFLINE_DELAY) {
      return NetCondition.offline;
    }
    if (failedPingCount >= UNREACHABLE_PING_COUNT) return NetCondition.serverUnreachable;
    if (hasRejected) return NetCondition.rejected;
    if (hasExpired) return NetCondition.expired;
    if (reconnectedTimes.length > UNSTABLE_RECONNECT_COUNT) return NetCondition.unstable;
    if (isSlow) return NetCondition.slow;
    if (recoveredAt != null) return NetCondition.recovering;
    return NetCondition.normal;
  }

  /// 깜빡임을 막는다. 정상에서 벗어날 때와, 다시 연결됨이 스스로 끝날 때는 바로 바꾼다.
  bool _isHeld(NetCondition candidate, DateTime now) =>
      condition != NetCondition.normal &&
      condition != NetCondition.recovering &&
      now.difference(changedAt) < MIN_HOLD;

  NetSnapshot _copy({
    NetCondition? condition,
    DateTime? changedAt,
    DateTime? Function()? disconnectedAt,
    int? failedPingCount,
    List<DateTime>? reconnectedTimes,
    List<int>? speeds,
    bool? isResponseSlow,
    bool? isSlow,
    DateTime? Function()? fastSince,
    DateTime? Function()? recoveredAt,
    int? pendingCount,
    bool? hasRejected,
    bool? hasExpired,
  }) =>
      NetSnapshot(
        condition: condition ?? this.condition,
        changedAt: changedAt ?? this.changedAt,
        disconnectedAt: disconnectedAt == null ? this.disconnectedAt : disconnectedAt(),
        failedPingCount: failedPingCount ?? this.failedPingCount,
        reconnectedTimes: reconnectedTimes ?? this.reconnectedTimes,
        speeds: speeds ?? this.speeds,
        isResponseSlow: isResponseSlow ?? this.isResponseSlow,
        isSlow: isSlow ?? this.isSlow,
        fastSince: fastSince == null ? this.fastSince : fastSince(),
        recoveredAt: recoveredAt == null ? this.recoveredAt : recoveredAt(),
        pendingCount: pendingCount ?? this.pendingCount,
        hasRejected: hasRejected ?? this.hasRejected,
        hasExpired: hasExpired ?? this.hasExpired,
      );
}
