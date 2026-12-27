import 'dart:async';

import '../entities/net_condition.dart';
import '../entities/simulated_case.dart';
import '../entities/upload.dart';
import '../repositories/network_repository.dart';
import 'observable.dart';
import 'transfer_use_cases.dart';

/// 연결 여부, 서버 응답, 전송 결과를 모아 앱 전체의 통신 상황 하나를 정한다.
class NetworkUseCases with Observable {
  static const Duration TICK_INTERVAL = Duration(seconds: 1);
  static const int NORMAL_PING_TICK_COUNT = 60;
  static const int PROBLEM_PING_TICK_COUNT = 15;

  final NetworkRepository _repository;
  final TransferUseCases _transferUseCases;
  final DateTime Function() _now;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  Timer? _timer;
  int _tickCount = 0;
  bool _isPinging = false;
  DateTime? _simulatedAt;
  SimulatedCase _simulation = SimulatedCase.normal;
  late NetSnapshot _snapshot = NetSnapshot(changedAt: _now());

  NetworkUseCases(this._repository, this._transferUseCases, {this._now = DateTime.now});

  SimulatedCase get simulation => _simulation;

  NetCondition get condition => _simulation.condition ?? _snapshot.condition;

  /// 앱이 열려 있을 때만 확인한다.
  void start() {
    if (_timer != null) return;
    _subscriptions
      ..add(_repository.connectivity.listen(
        (isConnected) => _update(_snapshot.onConnectivity(isConnected: isConnected, at: _now())),
      ))
      ..add(_transferUseCases.speeds.listen(
        (speed) => _update(_snapshot.onUploadSpeed(bytesPerSecond: speed, at: _now())),
      ))
      ..add(_transferUseCases.changes.listen((_) => _handleUploads()));
    _timer = Timer.periodic(TICK_INTERVAL, (_) => _handleTick());
    unawaited(checkServer());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
  }

  Future<void> checkServer() async {
    if (_isPinging) return;
    _isPinging = true;
    _tickCount = 0;
    final response = await _repository.ping();
    _isPinging = false;
    _update(_snapshot.onPing(response: response, at: _now()));
  }

  Future<void> simulate(SimulatedCase simulation) async {
    _simulation = simulation;
    _simulatedAt = _now();
    notifyChanged();
    await _transferUseCases.simulate(simulation);
  }

  void _handleTick() {
    _tickCount++;
    final hasProblem = _snapshot.condition != NetCondition.normal || _snapshot.failedPingCount > 0;
    if (_tickCount >= (hasProblem ? PROBLEM_PING_TICK_COUNT : NORMAL_PING_TICK_COUNT)) unawaited(checkServer());
    _endSimulationIfFinished();
    _update(_snapshot.evaluate(_now()));
  }

  /// `다시 연결됨`과 `보관 기간 지남`은 밀린 전송이 끝나면 스스로 정상으로 돌아간다.
  void _endSimulationIfFinished() {
    final isTemporary = _simulation == SimulatedCase.recovering || _simulation == SimulatedCase.expired;
    if (!isTemporary || _transferUseCases.pendingCount > 0) return;
    if (_now().difference(_simulatedAt!) >= NetSnapshot.RECOVERED_HOLD) unawaited(simulate(SimulatedCase.normal));
  }

  void _handleUploads() {
    final uploads = _transferUseCases.uploads;
    _update(_snapshot.onUploads(
      pendingCount: _transferUseCases.pendingCount,
      hasRejected: uploads.any((u) => u.status == UploadStatus.rejected),
      hasExpired: uploads.any((u) => u.isPending && u.isRestarted),
      at: _now(),
    ));
  }

  void _update(NetSnapshot next) {
    final wasBlocked = _snapshot.condition.isBlocked;
    final hasChanged = next.condition != _snapshot.condition;
    _snapshot = next;
    if (!hasChanged) return;
    notifyChanged();
    if (wasBlocked && !next.condition.isBlocked) unawaited(_transferUseCases.resumeWaiting());
  }
}
