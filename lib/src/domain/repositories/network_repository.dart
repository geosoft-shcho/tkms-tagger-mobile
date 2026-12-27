abstract class NetworkRepository {
  Stream<bool> get connectivity;

  /// 서버 응답 시간. 제때 응답하지 않으면 null
  Future<Duration?> ping();
}
