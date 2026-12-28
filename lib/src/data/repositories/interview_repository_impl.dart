import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/annotation.dart';
import '../../domain/entities/interview.dart';
import '../../domain/entities/source_file.dart';
import '../../domain/repositories/interview_repository.dart';
import '../datasources/local/json_file.dart';
import '../datasources/local/sample_data.dart';
import '../models/interview_model.dart';

/// `users/{user_id}/sessions/{session_id}/` 아래에 `session.json`, `sources/`, `answers/`를 둔다.
/// 경로는 항상 ID로 다시 만든다. iOS는 앱을 업데이트하면 절대 경로가 바뀔 수 있다.
class InterviewRepositoryImpl implements InterviewRepository {
  static const String _SESSION_FILE_NAME = 'session.json';
  static const String _DELETED_MARK_NAME = 'deleted';
  static const String _INDEX_FILE_NAME = 'index.json';

  final Directory _root;
  final AssetBundle _assets;
  final DateTime Function() _now;
  String _userId = '';
  List<String> _orderedIds = [];
  Future<void> _lastCommit = Future.value();

  InterviewRepositoryImpl(this._root, {AssetBundle? assets, this._now = DateTime.now})
      : _assets = assets ?? rootBundle;

  Directory get _userDirectory => Directory('${_root.path}/users/$_userId');

  Directory get _sessionsDirectory => Directory('${_userDirectory.path}/sessions');

  File get _indexFile => File('${_userDirectory.path}/$_INDEX_FILE_NAME');

  @override
  Future<List<Interview>> open(String userId) async {
    await _lastCommit;
    _userId = userId;
    if (!_indexFile.existsSync()) await _createSamples();
    final json = await readJsonFile(_indexFile);
    _orderedIds = json is List ? json.cast<String>().toList() : [];
    final interviews = <Interview>[];
    final sessionDirectories = _sessionsDirectory.existsSync()
        ? _sessionsDirectory.listSync().whereType<Directory>().toList()
        : <Directory>[];
    for (final directory in sessionDirectories) {
      if (File('${directory.path}/$_DELETED_MARK_NAME').existsSync()) {
        await directory.delete(recursive: true);
        continue;
      }
      final session = await readJsonFile(File('${directory.path}/$_SESSION_FILE_NAME'));
      if (session is Map<String, dynamic>) interviews.add(InterviewModel.toDomain(session));
    }
    // 목록 순서를 저장하기 전에 꺼졌으면 순서에 없는 인터뷰가 있다. 새 인터뷰이므로 맨 앞에 둔다.
    interviews.sort((a, b) => _orderedIds.indexOf(a.id).compareTo(_orderedIds.indexOf(b.id)));
    _orderedIds = [for (final interview in interviews) interview.id];
    final recovered = _withoutDuplicateFiles(interviews);
    for (final interview in recovered) {
      _deleteUnusedAnswers(interview);
    }
    return recovered;
  }

  @override
  Future<void> commit({List<Interview> saved = const [], List<String> removedIds = const []}) {
    final previous = _lastCommit;
    final commit = previous.catchError((_) {}).then((_) => _write(saved, removedIds));
    _lastCommit = commit.catchError((_) {});
    return commit;
  }

  @override
  Future<void> importSource({
    required String sessionId,
    required SourceFile file,
    required NewFile content,
  }) async {
    final target = File(sourcePath(sessionId, file));
    await target.parent.create(recursive: true);
    final sink = target.openWrite();
    try {
      await sink.addStream(content.read());
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  @override
  Future<String> storeAnswer({
    required String sessionId,
    required String annotationId,
    required String temporaryPath,
  }) async {
    final extension = temporaryPath.split('.').last;
    var fileName = 'resp_$annotationId.$extension';
    for (var take = 2; File(answerPath(sessionId, fileName)).existsSync(); take++) {
      fileName = 'resp_${annotationId}_r$take.$extension';
    }
    final target = File(answerPath(sessionId, fileName));
    await target.parent.create(recursive: true);
    try {
      await File(temporaryPath).rename(target.path);
    } on FileSystemException {
      // 임시 폴더가 다른 저장 영역이면 이름을 바꿀 수 없다.
      await File(temporaryPath).copy(target.path);
      await File(temporaryPath).delete();
    }
    return fileName;
  }

  @override
  Future<bool> saveAnswerCopy(String sessionId, String mediaFileName, RecordMode mode) async {
    if (kIsWeb) return true;
    final path = answerPath(sessionId, mediaFileName);
    try {
      if (mode == RecordMode.videoAudio) {
        await Gal.putVideo(path);
        return true;
      }
      final name = '답변음성_${DateFormat('yyyyMMdd_HHmmss').format(_now())}';
      final extension = mediaFileName.split('.').last;
      if (Platform.isIOS) {
        final documents = await getApplicationDocumentsDirectory();
        await File(path).copy('${documents.path}/$name.$extension');
      } else {
        await FileSaver.instance.saveToDownloads(
          name: name,
          filePath: path,
          fileExtension: extension,
          mimeType: MimeType.custom,
          customMimeType: 'audio/wav',
          subfolder: 'TKMS Tagger',
        );
      }
      return true;
    } on Exception {
      return false;
    }
  }

  @override
  Future<void> deleteSources(Interview interview) async {
    for (final file in interview.files) {
      final source = File(sourcePath(interview.id, file));
      if (source.existsSync()) await source.delete();
    }
  }

  @override
  Future<StorageUsage> measureUsage() async {
    var fileCount = 0, byteCount = 0;
    if (_sessionsDirectory.existsSync()) {
      await for (final entity in _sessionsDirectory.list(recursive: true)) {
        final isMedia = entity.path.contains('/sources/') || entity.path.contains('/answers/');
        if (entity is! File || !isMedia) continue;
        fileCount++;
        byteCount += await entity.length();
      }
    }
    return StorageUsage(fileCount: fileCount, byteCount: byteCount);
  }

  @override
  String sourcePath(String sessionId, SourceFile file) =>
      '${_sessionsDirectory.path}/$sessionId/sources/${file.id}.${file.extension}';

  @override
  String answerPath(String sessionId, String mediaFileName) =>
      '${_sessionsDirectory.path}/$sessionId/answers/$mediaFileName';

  /// 새 위치에 모두 기록한 뒤 이전 것을 지워, 도중에 꺼져도 파일을 잃지 않게 한다.
  Future<void> _write(List<Interview> saved, List<String> removedIds) async {
    for (final interview in saved) {
      for (final file in interview.files) {
        if (file.isDownloaded) await _bringSource(interview.id, file);
      }
      await writeJsonFile(
        File('${_sessionsDirectory.path}/${interview.id}/$_SESSION_FILE_NAME'),
        InterviewModel.toJson(interview),
      );
      final mark = _deletedMarkOf(interview.id);
      if (mark.existsSync()) await mark.delete();
    }
    for (final id in removedIds) {
      await _deletedMarkOf(id).create(recursive: true);
    }
    for (final interview in saved) {
      await _deleteMovedSources(interview);
    }
    final savedIds = [for (final interview in saved) interview.id];
    final nextIds = [
      for (final id in savedIds)
        if (!_orderedIds.contains(id)) id,
      for (final id in _orderedIds)
        if (!removedIds.contains(id)) id,
    ];
    if (nextIds.join() == _orderedIds.join()) return;
    _orderedIds = nextIds;
    await writeJsonFile(_indexFile, nextIds);
  }

  File _deletedMarkOf(String sessionId) => File('${_sessionsDirectory.path}/$sessionId/$_DELETED_MARK_NAME');

  /// 다른 인터뷰에서 옮겨 온 파일이면 그 폴더에서 복사한다.
  Future<void> _bringSource(String sessionId, SourceFile file) async {
    final target = File(sourcePath(sessionId, file));
    if (target.existsSync()) return;
    for (final directory in _sessionsDirectory.listSync().whereType<Directory>()) {
      final candidate = File('${directory.path}/sources/${file.id}.${file.extension}');
      if (!candidate.existsSync()) continue;
      await target.parent.create(recursive: true);
      final temporary = await candidate.copy('${target.path}.tmp');
      await temporary.rename(target.path);
      return;
    }
  }

  /// 다른 인터뷰로 옮겨 간 원본만 지운다. 옮긴 곳에 없는 파일은 건드리지 않는다.
  Future<void> _deleteMovedSources(Interview interview) async {
    final directory = Directory('${_sessionsDirectory.path}/${interview.id}/sources');
    if (!directory.existsSync()) return;
    final usedNames = {for (final file in interview.files) '${file.id}.${file.extension}'};
    for (final entity in directory.listSync().whereType<File>()) {
      final name = entity.path.split('/').last;
      if (usedNames.contains(name)) continue;
      final doesExistElsewhere = _sessionsDirectory.listSync().whereType<Directory>().any(
            (other) => !other.path.endsWith('/${interview.id}') && File('${other.path}/sources/$name').existsSync(),
          );
      if (doesExistElsewhere) await entity.delete();
    }
  }

  /// 파일을 옮기다 꺼지면 두 인터뷰에 같은 파일이 있을 수 있다. 새 인터뷰(목록 앞쪽) 것만 남긴다.
  List<Interview> _withoutDuplicateFiles(List<Interview> interviews) {
    final seenIds = <String>{};
    final recovered = <Interview>[];
    for (final interview in interviews) {
      final files = [
        for (final file in interview.files)
          if (seenIds.add(file.id)) file,
      ];
      if (files.isNotEmpty) recovered.add(interview.copyWith(files: files));
    }
    return recovered;
  }

  /// 다시 녹화했거나 지운 답변 파일을 정리한다. 실행 취소를 위해 앱을 다시 열 때까지 남겨 둔다.
  void _deleteUnusedAnswers(Interview interview) {
    final directory = Directory('${_sessionsDirectory.path}/${interview.id}/answers');
    if (!directory.existsSync()) return;
    final usedNames = {for (final annotation in interview.annotations) annotation.mediaFileName};
    for (final file in directory.listSync().whereType<File>()) {
      if (!usedNames.contains(file.path.split('/').last)) file.deleteSync();
    }
  }

  Future<void> _createSamples() async {
    final interviews = SampleData.create(_now());
    for (final interview in interviews) {
      for (final file in interview.files) {
        if (file.isDownloaded) await _copyAsset(SampleData.assetOf(file), sourcePath(interview.id, file));
      }
      if (interview.annotations.isNotEmpty) {
        await _copyAsset(SampleData.ANSWER_ASSET, answerPath(interview.id, SampleData.ANSWER_FILE_NAME));
      }
    }
    _orderedIds = [];
    await _write(interviews, const []);
  }

  Future<void> _copyAsset(String asset, String path) async {
    final data = await _assets.load(asset);
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  }
}
