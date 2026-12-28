import '../entities/user.dart';
import 'auth_use_cases.dart';
import 'file_import_use_cases.dart';
import 'interview_use_cases.dart';
import 'network_use_cases.dart';
import 'transfer_use_cases.dart';

/// 로그인한 사용자에 묶인 상태를 한곳에서 열고 닫는다.
class SessionUseCases {
  final AuthUseCases _authUseCases;
  final InterviewUseCases _interviewUseCases;
  final TransferUseCases _transferUseCases;
  final FileImportUseCases _fileImportUseCases;
  final NetworkUseCases _networkUseCases;
  String? _userId;

  SessionUseCases(
    this._authUseCases,
    this._interviewUseCases,
    this._transferUseCases,
    this._fileImportUseCases,
    this._networkUseCases,
  );

  bool get isOpen => _userId != null;

  /// 사용자가 바뀌었으면 이전 세션을 닫고 새로 연다. 새 세션을 끝까지 열었을 때만 true
  Future<bool> sync(User? user) async {
    if (user?.id == _userId) return false;
    await close();
    if (user == null) return false;
    _userId = user.id;
    await _interviewUseCases.open(userId: user.id, userName: user.name);
    if (_userId != user.id) return false;
    await _transferUseCases.open(user.id);
    if (_userId != user.id) return false;
    _networkUseCases.start();
    await _authUseCases.refresh();
    if (_userId != user.id) return false;
    await _fileImportUseCases.open(user.id);
    return _userId == user.id;
  }

  Future<void> close() async {
    if (_userId == null) return;
    _userId = null;
    _networkUseCases.close();
    _fileImportUseCases.close();
    await _transferUseCases.close();
    _interviewUseCases.close();
  }
}
