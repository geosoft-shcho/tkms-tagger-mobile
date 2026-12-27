import '../../../domain/entities/simulated_case.dart';

/// 아직 없는 TKMS 서버를 흉내 낸다. 개발용 `상황 바꾸기`가 응답을 바꾼다.
class MockServer {
  final Future<bool> Function() _checkConnected;

  MockServer(this._checkConnected);

  SimulatedCase simulation = SimulatedCase.normal;

  bool get isBlocked => simulation.condition?.isBlocked ?? false;

  Duration get latency => simulation == SimulatedCase.slow ? const Duration(seconds: 4) : const Duration(milliseconds: 600);

  Future<bool> isReachable() async => !isBlocked && await _checkConnected();
}
