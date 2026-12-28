import 'dart:async';
import 'dart:math';

import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/asset.dart';
import '../../../domain/entities/simulated_case.dart';
import '../../../domain/entities/source_file.dart';
import '../../../domain/repositories/asset_repository.dart';
import '../../../domain/repositories/file_import_repository.dart';
import '../../../domain/repositories/interview_repository.dart';
import '../../../domain/use_cases/file_import_use_cases.dart';
import '../../../domain/use_cases/interview_use_cases.dart';
import '../../../domain/use_cases/network_use_cases.dart';
import '../../../domain/use_cases/transfer_use_cases.dart';
import '../../app_view_model.dart';
import '../../navigation/app_coordinator.dart';

/// 파일을 고르거나 찍어 새 인터뷰로 묶거나, 열어 둔 인터뷰에 추가한다.
class AddFilesViewModel extends ChangeNotifier {
  final FileImportUseCases _fileImportUseCases;
  final InterviewUseCases _interviewUseCases;
  final TransferUseCases _transferUseCases;
  final NetworkUseCases _networkUseCases;
  final AppViewModel _appViewModel;
  final AppCoordinator _coordinator;
  int _doneCount = 0;
  int _totalCount = 0;
  String _assetQuery = '';
  List<Asset> _assets = const [];
  String? _nextAssetPageToken;
  bool _isLoadingAssets = false;
  bool _hasAssetError = false;
  List<Asset> _pickedAssets = const [];
  int _assetRequestCount = 0;

  AddFilesViewModel(
    this._fileImportUseCases,
    this._interviewUseCases,
    this._transferUseCases,
    this._networkUseCases,
    this._appViewModel,
    this._coordinator,
  );

  List<NewFile> get captures => _fileImportUseCases.captures;

  /// `3개 중 2개 준비 중`
  String get progressText => '$_totalCount개 중 ${min(_doneCount + 1, _totalCount)}개 준비 중';

  double get progress => _totalCount == 0 ? 0 : _doneCount / _totalCount;

  String get assetQuery => _assetQuery;
  List<Asset> get assets => _assets;
  bool get hasMoreAssets => _nextAssetPageToken != null;
  bool get isLoadingAssets => _isLoadingAssets;
  bool get hasAssetError => _hasAssetError;
  int get pickedAssetCount => _pickedAssets.length;

  /// 고른 순서(1부터). 고르지 않았으면 0
  int pickedOrderOf(Asset asset) => _pickedAssets.indexWhere((picked) => picked.id == asset.id) + 1;

  /// 파일 선택 목록의 어떤 인터뷰에 이미 든 에셋은 고를 수 없다.
  bool isInList(Asset asset) => _interviewUseCases.hasFile(asset.id);

  Future<List<NewFile>> pickFiles({bool onlyGallery = false}) =>
      _fileImportUseCases.pickFiles(onlyGallery: onlyGallery);

  /// 취소하면 false. 권한이 없으면 [CaptureDeniedException]을 던진다.
  Future<bool> capture(CaptureKind kind) async {
    if (_networkUseCases.simulation == SimulatedCase.cameraDenied) throw const CaptureDeniedException();
    final file = await _fileImportUseCases.capture(kind);
    if (file == null) return false;
    if (!await _fileImportUseCases.saveToGallery(file, kind)) {
      _appViewModel.showMessage('갤러리에 저장하지 못했습니다. 촬영한 파일은 앱에 보관했습니다.');
    }
    return true;
  }

  Future<void> removeCapture(NewFile file) async {
    await _fileImportUseCases.removeCapture(file);
    notifyListeners();
  }

  /// 에셋 시트를 열 때 검색어와 고른 것을 비우고 첫 쪽부터 불러온다.
  Future<void> openAssets() {
    _assetQuery = '';
    _pickedAssets = const [];
    return _loadAssets();
  }

  Future<void> didChangeAssetQuery(String query) {
    _assetQuery = query;
    return _loadAssets();
  }

  Future<void> didTapMoreAssets() => _loadAssets(pageToken: _nextAssetPageToken);

  /// 첫 쪽에서 실패했으면 처음부터, `더 보기`에서 실패했으면 그 쪽부터 다시 부른다.
  Future<void> didTapRetryAssets() => _loadAssets(pageToken: _assets.isEmpty ? null : _nextAssetPageToken);

  void didTogglePickAsset(Asset asset) {
    if (isInList(asset)) return;
    _pickedAssets = pickedOrderOf(asset) > 0
        ? [for (final picked in _pickedAssets) if (picked.id != asset.id) picked]
        : [..._pickedAssets, asset];
    notifyListeners();
  }

  /// 고른 에셋을 인터뷰로 묶거나 열어 둔 인터뷰에 더한 뒤 모두 받는다.
  /// 받지 못하면 안내하고 파일 선택으로 간다. 받지 못한 원본은 카드를 눌러 다시 받는다.
  Future<void> addAssets({required bool isForOpenInterview}) async {
    final assets = _pickedAssets;
    _pickedAssets = const [];
    _totalCount = assets.length;
    _doneCount = 0;
    isForOpenInterview
        ? await _interviewUseCases.appendAssets(assets)
        : await _interviewUseCases.createInterviewFromAssets(assets);
    final interviewId = _interviewUseCases.openInterview!.id;
    final assetIds = {for (final asset in assets) asset.id};
    final subscription = _interviewUseCases.changes.listen((_) {
      final files = _interviewUseCases.findInterview(interviewId)?.files ?? const [];
      _handleProgress(files.where((file) => assetIds.contains(file.id) && file.isDownloaded).length);
    });
    try {
      await _transferUseCases.download(interviewId);
      _coordinator.go(AppStep.metadata);
    } on Exception {
      _appViewModel.showMessage('서버 파일을 받지 못했습니다. 통신이 되면 카드를 눌러 다시 받으세요.');
      _coordinator.go(AppStep.home);
    } finally {
      unawaited(subscription.cancel());
    }
  }

  Future<void> addFiles(List<NewFile> files, {required bool isForOpenInterview}) async {
    _totalCount = files.length;
    _doneCount = 0;
    final failedNames = isForOpenInterview
        ? await _interviewUseCases.appendNewFiles(files, onProgress: _handleProgress)
        : await _interviewUseCases.createInterview(files, onProgress: _handleProgress);
    if (files.any((file) => file.isCapturedInApp)) await _fileImportUseCases.clearCaptures();
    if (failedNames.isNotEmpty) {
      _appViewModel.showMessage(
        '읽지 못한 파일: ${failedNames.join(', ')}. '
        '지원 형식은 ${MediaType.TYPES_BY_EXTENSION.keys.join(', ')}입니다.',
      );
    }
    if (failedNames.length == files.length) return;
    await _transferUseCases.uploadSources(_interviewUseCases.openInterview!);
    _coordinator.go(AppStep.metadata);
  }

  /// 파일이 하나인 인터뷰의 원본을 바꾼다.
  Future<void> replaceFile(String interviewId, NewFile file) async {
    final failedNames = await _interviewUseCases.replaceFile(interviewId, file);
    if (failedNames.isNotEmpty) {
      _appViewModel.showMessage('읽지 못한 파일: ${failedNames.first}');
      return;
    }
    await _transferUseCases.uploadSources(_interviewUseCases.findInterview(interviewId)!);
  }

  void _handleProgress(int doneCount) {
    _doneCount = doneCount;
    notifyListeners();
  }

  /// [pageToken]이 없으면 첫 쪽부터 다시 부른다. 검색어가 바뀌는 사이 늦게 온 앞 응답은 버린다.
  Future<void> _loadAssets({String? pageToken}) async {
    final requestCount = ++_assetRequestCount;
    if (pageToken == null) {
      _assets = const [];
      _nextAssetPageToken = null;
    }
    _isLoadingAssets = true;
    _hasAssetError = false;
    notifyListeners();
    try {
      final page = await _fileImportUseCases.fetchAssets(query: _assetQuery, pageToken: pageToken);
      if (requestCount != _assetRequestCount) return;
      _assets = [..._assets, ...page.assets];
      _nextAssetPageToken = page.nextPageToken;
    } on AssetException {
      if (requestCount != _assetRequestCount) return;
      _hasAssetError = true;
    }
    _isLoadingAssets = false;
    notifyListeners();
  }
}
