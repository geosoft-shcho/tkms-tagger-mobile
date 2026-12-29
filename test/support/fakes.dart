import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:tkms_tagger/src/data/datasources/local/sample_data.dart';
import 'package:tkms_tagger/src/domain/entities/annotation.dart';
import 'package:tkms_tagger/src/domain/entities/asset.dart';
import 'package:tkms_tagger/src/domain/entities/interview.dart';
import 'package:tkms_tagger/src/domain/entities/source_file.dart';
import 'package:tkms_tagger/src/domain/entities/upload.dart';
import 'package:tkms_tagger/src/domain/entities/user.dart';
import 'package:tkms_tagger/src/domain/repositories/asset_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/auth_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/file_import_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/interview_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/media_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/network_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/settings_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/transcription_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/transfer_repository.dart';
import 'package:tkms_tagger/src/presentation/core/media/answer_recorder.dart';
import 'package:tkms_tagger/src/presentation/core/media/media_player.dart';
import 'package:tkms_tagger/src/presentation/core/media/microphone.dart';

const User TEST_USER = User(id: 'engineer01', name: '이엔지니어');

class FakeAuthRepository implements AuthRepository {
  User? savedUser = TEST_USER;
  bool canRestore = true;
  RefreshResult refreshResult = RefreshResult.refreshed;
  LoginFailureReason? loginFailure;

  @override
  Future<User?> restoreUser() async => canRestore ? savedUser : throw Exception('읽기 실패');

  @override
  Future<User> login({required String loginId, required String password}) async {
    if (loginFailure case final reason?) throw LoginException(reason);
    refreshResult = RefreshResult.refreshed;
    return savedUser = TEST_USER;
  }

  @override
  Future<RefreshResult> refresh() async => refreshResult;

  @override
  Future<void> logout() async => savedUser = null;
}

class FakeInterviewRepository implements InterviewRepository {
  final Map<String, Interview> _interviewsById = {};
  int answerCount = 0;
  bool isAnswerCopyFailing = false;
  final List<String> answerCopyNames = [];

  FakeInterviewRepository({List<Interview>? interviews}) {
    for (final interview in interviews ?? SampleData.create(DateTime(2026, 12, 24, 14))) {
      _interviewsById[interview.id] = interview;
    }
  }

  @override
  Future<List<Interview>> open(String userId) async => _interviewsById.values.toList();

  @override
  Future<void> commit({List<Interview> saved = const [], List<String> removedIds = const []}) async {
    for (final interview in saved) {
      _interviewsById[interview.id] = interview;
    }
    removedIds.forEach(_interviewsById.remove);
  }

  @override
  Future<void> importSource({
    required String sessionId,
    required SourceFile file,
    required NewFile content,
  }) =>
      content.read().drain<void>();

  @override
  Future<String> storeAnswer({
    required String sessionId,
    required String annotationId,
    required String temporaryPath,
  }) async =>
      'resp_${annotationId}_${++answerCount}.${temporaryPath.split('.').last}';

  @override
  Future<bool> saveAnswerCopy(String sessionId, String mediaFileName, RecordMode mode) async {
    if (isAnswerCopyFailing) return false;
    answerCopyNames.add(mediaFileName);
    return true;
  }

  @override
  Future<void> deleteSources(Interview interview) async {}

  @override
  Future<StorageUsage> measureUsage() async => const StorageUsage(fileCount: 3, byteCount: 2048);

  @override
  String sourcePath(String sessionId, SourceFile file) => '/fake/$sessionId/${file.id}.${file.extension}';

  @override
  String answerPath(String sessionId, String mediaFileName) => '/fake/$sessionId/$mediaFileName';
}

class FakeSettingsRepository implements SettingsRepository {
  final List<String> names = ['김명장', '박명장', '정명장'];

  @override
  Future<List<String>> loadRecentInterviewees() async => names;

  @override
  Future<void> addRecentInterviewee(String name) async {}
}

class FakeNetworkRepository implements NetworkRepository {
  final StreamController<bool> connectivityController = StreamController.broadcast();
  Duration? response = const Duration(milliseconds: 20);

  @override
  Stream<bool> get connectivity => connectivityController.stream;

  @override
  Future<Duration?> ping() async => response;
}

class FakeTranscriptionRepository implements TranscriptionRepository {
  bool canTranscribe = true;

  @override
  Future<String> fetchTranscript({required String sessionId, required String annotationId}) async =>
      canTranscribe ? '샘플 자막 $annotationId' : throw const TranscriptionException();
}

class FakeMediaRepository implements MediaRepository {
  @override
  Stream<double> download({required String sessionId, required SourceFile file}) => Stream.value(1);
}

/// 샘플 에셋을 한 쪽에 모두 준다.
class FakeAssetRepository implements AssetRepository {
  List<Asset> assets = SampleData.assets(DateTime(2026, 12, 28));
  bool isReachable = true;

  @override
  Future<AssetPage> fetchAssets({String query = '', String? pageToken}) async {
    if (!isReachable) throw const AssetException();
    return AssetPage(assets: [for (final asset in assets) if (asset.name.contains(query)) asset]);
  }
}

class FakeFileImportRepository implements FileImportRepository {
  List<NewFile> picked = const [];
  List<NewFile> leftCaptures = const [];
  bool isDenied = false;
  bool isGallerySaveFailing = false;
  final List<String> galleryNames = [];

  @override
  Future<List<NewFile>> pickFiles({required bool onlyGallery}) async => picked;

  @override
  Future<NewFile?> capture(CaptureKind kind, {required String baseName}) async => isDenied
      ? throw const CaptureDeniedException()
      : newFile('$baseName.${kind == CaptureKind.photo ? 'jpg' : 'mp4'}', isCapturedInApp: true);

  @override
  Future<List<NewFile>> open({required String userId, required String baseName}) async => leftCaptures;

  @override
  Future<void> deleteCapture(String name) async {}

  @override
  Future<bool> saveToGallery(String name, CaptureKind kind) async {
    if (isGallerySaveFailing) return false;
    galleryNames.add(name);
    return true;
  }
}

NewFile newFile(String name, {bool isCapturedInApp = false, bool isReadable = true}) => NewFile(
      name: name,
      isCapturedInApp: isCapturedInApp,
      read: () => isReadable ? Stream.value([1, 2, 3]) : Stream.error(Exception('읽기 실패')),
    );

/// 올리는 과정을 테스트가 직접 움직인다. 닫혀 있어도 [finish]는 기록을 바꾼다.
class FakeTransferRepository implements TransferRepository {
  final Map<String, Upload> uploadsByKey = {};
  final StreamController<void> _changes = StreamController.broadcast(sync: true);
  bool _isOpen = false;
  int resumeCount = 0;

  @override
  List<Upload> get uploads => _isOpen ? uploadsByKey.values.toList() : const [];

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Stream<int> get speeds => const Stream.empty();

  @override
  Future<void> open({required String userId, required String createdBy}) async => _isOpen = true;

  @override
  Future<void> close() async {
    _isOpen = false;
    _changes.add(null);
  }

  @override
  Future<void> enqueueSource({
    required String sessionId,
    required String fileId,
    required String extension,
  }) async =>
      _add(Upload.sourceKey(fileId), UploadKind.source, sessionId, fileId: fileId);

  @override
  Future<void> enqueueAnswer({
    required String sessionId,
    required String fileId,
    required String annotationId,
    required String mediaFileName,
  }) async =>
      _add(Upload.answerKey(sessionId, mediaFileName), UploadKind.answer, sessionId, fileId: fileId);

  @override
  Future<void> enqueueManifest(Interview interview) async =>
      _add(Upload.manifestKey(interview.id, interview.revision), UploadKind.manifest, interview.id);

  void _add(String key, UploadKind kind, String sessionId, {String fileId = ''}) {
    uploadsByKey[key] = Upload(
      key: key,
      uploadId: 'UP_${uploadsByKey.length}',
      kind: kind,
      sessionId: sessionId,
      fileId: fileId,
      path: key,
      size: 1024,
    );
    _changes.add(null);
  }

  void finish(bool Function(Upload upload) test, [UploadStatus status = UploadStatus.done]) {
    for (final upload in uploadsByKey.values.where(test).toList()) {
      uploadsByKey[upload.key] = upload.copyWith(status: status);
    }
    _changes.add(null);
  }

  /// 서버 보관 기간이 지나 처음부터 다시 올리는 것과 같다.
  void expire(bool Function(Upload upload) test) {
    for (final upload in uploadsByKey.values.where(test).toList()) {
      uploadsByKey[upload.key] = upload.copyWith(status: UploadStatus.waiting, isRestarted: true);
    }
    _changes.add(null);
  }

  @override
  Future<void> retryRejected(String sessionId) async =>
      finish((u) => u.sessionId == sessionId && u.status == UploadStatus.rejected, UploadStatus.waiting);

  @override
  Future<void> resumeWaiting() async => resumeCount++;

  @override
  Future<void> discard(bool Function(Upload upload) test) async =>
      uploadsByKey.removeWhere((_, upload) => test(upload));

  @override
  String encodeManifest(Interview interview) => '{"session_id": "${interview.id}"}';
}

/// 시간이 저절로 흐르지 않는 재생기
class FakePlayer extends MediaPlayer {
  static final List<FakePlayer> openPlayers = [];
  static int openedCount = 0;

  final String path;
  final bool isAudio;
  int _positionMs = 0;
  bool _isPlaying = false;
  bool isMuted = false;
  double rate = 1;

  FakePlayer(this.path, {required this.isAudio}) {
    openPlayers.add(this);
    openedCount++;
  }

  static Future<MediaPlayer> open(String path, {required bool isAudio}) async =>
      FakePlayer(path, isAudio: isAudio);

  static void reset() {
    openPlayers.clear();
    openedCount = 0;
  }

  void moveTo(int positionMs) {
    _positionMs = positionMs;
    notifyListeners();
  }

  @override
  int get positionMs => _positionMs;

  @override
  int get durationMs => 60000;

  @override
  bool get isPlaying => _isPlaying;

  @override
  double get aspectRatio => path.contains('SAMPLE_013') ? 9 / 16 : 16 / 9;

  @override
  Future<void> play() async {
    _isPlaying = true;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    _isPlaying = false;
    notifyListeners();
  }

  @override
  Future<void> seekTo(int positionMs) async => moveTo(positionMs);

  @override
  Future<void> setRate(double rate) async => this.rate = rate;

  @override
  Future<void> setMuted({required bool isMuted}) async => this.isMuted = isMuted;

  @override
  Widget buildView() => const ColoredBox(color: Color(0xFF808080));

  @override
  Future<void> close() async {
    openPlayers.remove(this);
    dispose();
  }
}

class FakeRecorder implements AnswerRecorder {
  static RecordFailure? failure;
  static RecordFailure? prepareFailure;
  static int prepareCount = 0;

  /// 권한 창에 답하는 데 걸리는 시간
  static Duration prepareDelay = Duration.zero;

  /// 마지막으로 만든 녹화기의 카메라
  static CameraFacing? lastFacing;

  /// 마지막으로 만든 녹화기의 마이크
  static Microphone? lastMicrophone;

  /// 기기에 연결된 마이크
  static List<Microphone> microphones = const [];

  /// 마이크 목록을 읽은 횟수
  static int listCount = 0;

  static Future<List<Microphone>> listMicrophones() async {
    listCount++;
    return microphones;
  }

  final RecordMode mode;

  FakeRecorder(this.mode, CameraFacing facing, Microphone? microphone) {
    lastFacing = facing;
    lastMicrophone = microphone;
  }

  @override
  Future<void> prepare() async {
    prepareCount++;
    if (prepareDelay > Duration.zero) await Future<void>.delayed(prepareDelay);
    if (prepareFailure case final failure?) throw RecordException(failure);
  }

  @override
  Future<void> start() async {
    if (failure case final failure?) throw RecordException(failure);
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<String> stop() async => '/fake/temporary.${mode == RecordMode.audio ? 'wav' : 'mp4'}';

  @override
  Stream<double> get levels => const Stream.empty();

  @override
  Widget? buildPreview() => const ColoredBox(color: Color(0xFF404040));

  @override
  Future<void> close() async {}
}
