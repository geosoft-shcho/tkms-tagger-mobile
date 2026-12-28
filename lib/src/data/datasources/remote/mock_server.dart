/// 아직 없는 TKMS 서버 대신 응답한다. 실제 서버를 연동하면 이 클래스를 쓰는 저장소를 바꾼다.
class MockServer {
  final Future<bool> Function() _checkConnected;

  MockServer(this._checkConnected);

  Duration get latency => const Duration(milliseconds: 600);

  Future<bool> isReachable() => _checkConnected();
}
