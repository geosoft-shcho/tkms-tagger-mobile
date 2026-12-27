import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/simulated_case.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../../domain/use_cases/auth_use_cases.dart';
import '../../../domain/use_cases/network_use_cases.dart';
import '../../navigation/app_coordinator.dart';

class LoginViewModel extends ChangeNotifier {
  final AuthUseCases _authUseCases;
  final NetworkUseCases _networkUseCases;
  final AppCoordinator _coordinator;
  bool _isLoggingIn = false;
  bool _isPasswordVisible = false;
  String? _errorMessage;
  bool _isDisposed = false;

  LoginViewModel(this._authUseCases, this._networkUseCases, this._coordinator);

  bool get isLoggingIn => _isLoggingIn;

  bool get isPasswordVisible => _isPasswordVisible;

  String? get errorMessage => _errorMessage;

  /// 사용 중에 만료돼 다시 로그인하는 것인지
  bool get isRelogin => _authUseCases.user != null;

  void didTapShowPassword() {
    _isPasswordVisible = !_isPasswordVisible;
    notifyListeners();
  }

  Future<void> didTapLogin({required String loginId, required String password}) async {
    if (_isLoggingIn) return;
    _isLoggingIn = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _authUseCases.login(loginId: loginId, password: password);
      if (_networkUseCases.simulation == SimulatedCase.loginExpired) {
        await _networkUseCases.simulate(SimulatedCase.normal);
      }
      _coordinator.navigate(_coordinator.pathAfterLogin);
    } on LoginException catch (error) {
      _errorMessage = switch (error.reason) {
        LoginFailureReason.offline => '통신이 연결되면 로그인할 수 있습니다.',
        LoginFailureReason.wrongCredentials => '아이디 또는 비밀번호가 맞지 않습니다.',
      };
    } on Exception {
      _errorMessage = '로그인하지 못했습니다. 다시 시도해 주세요.';
    }
    _isLoggingIn = false;
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
