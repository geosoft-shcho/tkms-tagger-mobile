import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/domain/repositories/auth_repository.dart';
import 'package:tkms_tagger/src/domain/use_cases/auth_use_cases.dart';

import '../support/fakes.dart';

void main() {
  late FakeAuthRepository repository;
  late AuthUseCases auth;
  setUp(() {
    repository = FakeAuthRepository();
    auth = AuthUseCases(repository);
  });

  test('저장된 로그인으로 시작한다', () async {
    expect(auth.isRestored, isFalse);
    expect(await auth.restore(), TEST_USER);
    expect(auth.isRestored, isTrue);
  });

  test('저장된 로그인을 읽지 못하면 로그인하지 않은 것으로 본다', () async {
    repository.canRestore = false;
    expect(await auth.restore(), isNull);
    expect(auth.isRestored, isTrue);
  });

  test('통신 오류는 만료로 보지 않고, 서버가 거부했을 때만 만료다', () async {
    await auth.restore();
    repository.refreshResult = RefreshResult.unreachable;
    await auth.refresh();
    expect(auth.isExpired, isFalse);
    repository.refreshResult = RefreshResult.rejected;
    await auth.refresh();
    expect(auth.isExpired, isTrue);
    expect(auth.user, TEST_USER, reason: '만료돼도 녹화는 계속할 수 있다');
    await auth.login(loginId: 'engineer01', password: 'x');
    expect(auth.isExpired, isFalse);
  });

  test('로그아웃하면 사용자가 없어진다', () async {
    await auth.restore();
    await auth.logout();
    expect(auth.user, isNull);
  });
}
