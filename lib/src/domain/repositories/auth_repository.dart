import '../entities/user.dart';

enum LoginFailureReason { offline, wrongCredentials }

class LoginException implements Exception {
  final LoginFailureReason reason;

  const LoginException(this.reason);
}

enum RefreshResult { refreshed, unreachable, rejected }

abstract class AuthRepository {
  /// 기기에 저장된 로그인. 서버 응답을 기다리지 않는다.
  Future<User?> restoreUser();

  Future<User> login({required String loginId, required String password});

  /// 서버가 갱신 토큰을 거부했을 때만 [RefreshResult.rejected]다. 통신 오류는 만료가 아니다.
  Future<RefreshResult> refresh();

  Future<void> logout();
}
