import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/simulated_case.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/remote/mock_server.dart';

/// 샘플 계정으로 로그인하는 Mock. 갱신 토큰만 보안 저장소에 두고 비밀번호는 저장하지 않는다.
class AuthRepositoryImpl implements AuthRepository {
  static const String SAMPLE_LOGIN_ID = 'engineer01';
  static const String SAMPLE_PASSWORD = 'tagger2026';
  static const String _REFRESH_TOKEN_KEY = 'refresh_token';
  static const String _USER_ID_KEY = 'user_id';
  static const String _USER_NAME_KEY = 'user_name';
  static const String _HAS_LAUNCHED_KEY = 'has_launched';

  /// 샘플 계정. 사용자별로 보관이 나뉘는지 확인하도록 두 개를 둔다.
  static const Map<String, User> _USERS_BY_LOGIN_ID = {
    SAMPLE_LOGIN_ID: User(id: SAMPLE_LOGIN_ID, name: '이엔지니어'),
    'engineer02': User(id: 'engineer02', name: '최엔지니어'),
  };

  final MockServer _server;
  final FlutterSecureStorage _secureStorage;

  AuthRepositoryImpl(
    this._server, {
    this._secureStorage = const FlutterSecureStorage(
      iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
    ),
  });

  @override
  Future<User?> restoreUser() async {
    final preferences = await SharedPreferences.getInstance();
    // iOS는 앱을 지워도 보안 저장소의 값이 남을 수 있다.
    if (!(preferences.getBool(_HAS_LAUNCHED_KEY) ?? false)) {
      await _secureStorage.delete(key: _REFRESH_TOKEN_KEY);
      await preferences.setBool(_HAS_LAUNCHED_KEY, true);
      return null;
    }
    final token = await _secureStorage.read(key: _REFRESH_TOKEN_KEY);
    final id = preferences.getString(_USER_ID_KEY);
    final name = preferences.getString(_USER_NAME_KEY);
    return token == null || id == null || name == null ? null : User(id: id, name: name);
  }

  @override
  Future<User> login({required String loginId, required String password}) async {
    if (!await _server.isReachable()) throw const LoginException(LoginFailureReason.offline);
    await Future<void>.delayed(_server.latency);
    final user = _USERS_BY_LOGIN_ID[loginId];
    if (_server.simulation == SimulatedCase.loginFailure || user == null || password != SAMPLE_PASSWORD) {
      throw const LoginException(LoginFailureReason.wrongCredentials);
    }
    final preferences = await SharedPreferences.getInstance();
    await _secureStorage.write(
      key: _REFRESH_TOKEN_KEY,
      value: 'mock-refresh-${DateTime.now().millisecondsSinceEpoch}',
    );
    await preferences.setString(_USER_ID_KEY, user.id);
    await preferences.setString(_USER_NAME_KEY, user.name);
    return user;
  }

  @override
  Future<RefreshResult> refresh() async {
    if (!await _server.isReachable()) return RefreshResult.unreachable;
    return _server.simulation == SimulatedCase.loginExpired ? RefreshResult.rejected : RefreshResult.refreshed;
  }

  @override
  Future<void> logout() => _secureStorage.delete(key: _REFRESH_TOKEN_KEY);
}
