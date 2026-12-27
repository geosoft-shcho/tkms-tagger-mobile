import 'net_condition.dart';

/// 개발용 `상황 바꾸기` 항목. 이름은 와이어프레임과 같다.
enum SimulatedCase {
  normal('정상', null),
  offline('통신 끊김', NetCondition.offline),
  serverUnreachable('서버 접속 불가', NetCondition.serverUnreachable),
  unstable('자주 끊김', NetCondition.unstable),
  slow('느린 통신', NetCondition.slow),
  recovering('다시 연결됨', NetCondition.recovering),
  expired('서버 보관 기간 지남', NetCondition.expired),
  rejected('서버가 파일 거부', NetCondition.rejected),
  loginFailure('로그인 실패', null),
  loginExpired('로그인 만료', null),
  noFiles('파일 없음', null),
  cameraDenied('카메라 권한 거부', null),
  recordFailure('녹화 시작 실패', null),
  incomingCall('녹화 중 전화 수신', null);

  final String label;
  final NetCondition? condition;

  const SimulatedCase(this.label, this.condition);
}
