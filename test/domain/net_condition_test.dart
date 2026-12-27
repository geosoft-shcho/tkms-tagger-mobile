import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/domain/entities/net_condition.dart';

void main() {
  final start = DateTime(2026, 12, 24, 14);
  DateTime at(num seconds) => start.add(Duration(milliseconds: (seconds * 1000).round()));
  final initial = NetSnapshot(changedAt: start);

  test('3초보다 짧은 끊김은 알리지 않는다', () {
    var snapshot = initial.onConnectivity(isConnected: false, at: at(0)).evaluate(at(2));
    expect(snapshot.condition, NetCondition.normal);
    snapshot = snapshot.onConnectivity(isConnected: true, at: at(2.5)).evaluate(at(10));
    expect(snapshot.condition, NetCondition.normal);
  });

  test('끊김이 이어지면 알리고, 다시 연결되면 밀린 전송이 끝난 뒤 정상으로 돌아간다', () {
    var snapshot = initial.onConnectivity(isConnected: false, at: at(0)).evaluate(at(3));
    expect(snapshot.condition, NetCondition.offline);
    snapshot = snapshot
        .onUploads(pendingCount: 1, hasRejected: false, hasExpired: false, at: at(4))
        .onConnectivity(isConnected: true, at: at(9));
    expect(snapshot.condition, NetCondition.recovering);
    expect(snapshot.evaluate(at(30)).condition, NetCondition.recovering);
    snapshot = snapshot.onUploads(pendingCount: 0, hasRejected: false, hasExpired: false, at: at(31));
    expect(snapshot.condition, NetCondition.normal);
  });

  test('표시한 상황은 5초 안에 바꾸지 않아 깜빡이지 않는다', () {
    final offline = initial.onConnectivity(isConnected: false, at: at(0)).evaluate(at(3));
    final connected = offline.onConnectivity(isConnected: true, at: at(4));
    expect(connected.condition, NetCondition.offline);
    expect(connected.evaluate(at(8.1)).condition, isNot(NetCondition.offline));
  });

  test('응답이 두 번 없으면 서버 접속 불가로 본다', () {
    final once = initial.onPing(response: null, at: at(1));
    expect(once.condition, NetCondition.normal);
    expect(once.onPing(response: null, at: at(16)).condition, NetCondition.serverUnreachable);
  });

  test('5분 안에 3번 넘게 다시 연결되면 불안정하다', () {
    var snapshot = initial;
    for (var i = 0; i < 4; i++) {
      snapshot = snapshot
          .onConnectivity(isConnected: false, at: at(i * 10))
          .onConnectivity(isConnected: true, at: at(i * 10 + 1));
    }
    expect(snapshot.condition, NetCondition.unstable);
    expect(snapshot.evaluate(at(400)).condition, NetCondition.normal);
  });

  test('속도가 느리면 느린 통신이고, 1분 동안 빨라야 풀린다', () {
    var snapshot = initial;
    for (var i = 0; i < 3; i++) {
      snapshot = snapshot.onUploadSpeed(bytesPerSecond: 10 * 1024, at: at(i));
    }
    expect(snapshot.condition, NetCondition.slow);
    for (var i = 0; i < 3; i++) {
      snapshot = snapshot.onUploadSpeed(bytesPerSecond: 900 * 1024, at: at(10 + i));
    }
    expect(snapshot.evaluate(at(40)).condition, NetCondition.slow);
    expect(snapshot.evaluate(at(80)).condition, NetCondition.normal);
  });

  test('여러 상황이 겹치면 더 급한 것을 먼저 알린다', () {
    final rejected = initial.onUploads(pendingCount: 1, hasRejected: true, hasExpired: true, at: at(0));
    expect(rejected.condition, NetCondition.rejected);
    final offline = rejected.onConnectivity(isConnected: false, at: at(1)).evaluate(at(10));
    expect(offline.condition, NetCondition.offline);
  });
}
