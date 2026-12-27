import '../entities/user.dart';
import '../repositories/auth_repository.dart';
import 'observable.dart';

class AuthUseCases with Observable {
  final AuthRepository _repository;

  AuthUseCases(this._repository);

  User? _user;
  bool _isRestored = false;
  bool _isExpired = false;

  User? get user => _user;

  /// 저장된 로그인을 확인했는지. 그 전에는 스플래시를 보여준다.
  bool get isRestored => _isRestored;

  /// 로그인이 만료돼도 녹화와 확인은 막지 않고, 보낼 때만 다시 로그인하게 한다.
  bool get isExpired => _isExpired;

  /// 저장된 로그인을 읽는다. 읽지 못하면 로그인하지 않은 것으로 본다.
  Future<User?> restore() async {
    try {
      _user = await _repository.restoreUser();
    } on Exception {
      _user = null;
    }
    _isRestored = true;
    notifyChanged();
    return _user;
  }

  Future<User> login({required String loginId, required String password}) async {
    final user = await _repository.login(loginId: loginId.trim(), password: password);
    _user = user;
    _isExpired = false;
    notifyChanged();
    return user;
  }

  Future<void> refresh() async {
    if (_user == null) return;
    final result = await _repository.refresh();
    if (result == RefreshResult.unreachable) return;
    _isExpired = result == RefreshResult.rejected;
    notifyChanged();
  }

  Future<void> logout() async {
    await _repository.logout();
    _user = null;
    _isExpired = false;
    notifyChanged();
  }
}
