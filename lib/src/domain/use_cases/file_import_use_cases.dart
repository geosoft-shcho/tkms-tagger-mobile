import '../entities/asset.dart';
import '../repositories/asset_repository.dart';
import '../repositories/file_import_repository.dart';
import '../repositories/interview_repository.dart';
import 'observable.dart';

/// 파일 고르기, 연속 촬영, 서버 에셋 찾기. 찍은 파일은 인터뷰로 묶을 때까지 모아 둔다.
class FileImportUseCases with Observable {
  final FileImportRepository _repository;
  final AssetRepository _assetRepository;
  final DateTime Function() _now;

  FileImportUseCases(this._repository, this._assetRepository, {this._now = DateTime.now});

  List<NewFile> _captures = const [];

  /// 찍은 순서
  List<NewFile> get captures => _captures;

  Future<List<NewFile>> pickFiles({bool onlyGallery = false}) => _repository.pickFiles(onlyGallery: onlyGallery);

  /// 서버에 닿지 않으면 [AssetException]
  Future<AssetPage> fetchAssets({String query = '', String? pageToken}) =>
      _assetRepository.fetchAssets(query: query.trim(), pageToken: pageToken);

  /// 취소하면 null
  Future<NewFile?> capture(CaptureKind kind) async {
    final file = await _repository.capture(kind, baseName: _nextName(kind));
    if (file == null) return null;
    _captures = [..._captures, file];
    notifyChanged();
    return file;
  }

  Future<bool> saveToGallery(NewFile file, CaptureKind kind) => _repository.saveToGallery(file.name, kind);

  Future<void> open(String userId) async {
    _captures = await _repository.open(userId: userId, baseName: _nextName(CaptureKind.photo));
    notifyChanged();
  }

  /// 로그아웃할 때 목록만 비운다. 찍은 파일은 기기에 남아 다시 로그인하면 되찾는다.
  void close() {
    _captures = const [];
    notifyChanged();
  }

  Future<void> removeCapture(NewFile file) async {
    _captures = [..._captures]..remove(file);
    notifyChanged();
    await _repository.deleteCapture(file.name);
  }

  Future<void> clearCaptures() async {
    for (final file in _captures) {
      await removeCapture(file);
    }
  }

  /// `촬영사진_20261224_153012`. 시각을 번호로 써서 겹치지 않게 한다.
  String _nextName(CaptureKind kind) {
    final now = _now();
    String pad(int n) => n.toString().padLeft(2, '0');
    return '${kind == CaptureKind.photo ? '촬영사진' : '촬영영상'}_'
        '${now.year}${pad(now.month)}${pad(now.day)}_${pad(now.hour)}${pad(now.minute)}${pad(now.second)}';
  }
}
