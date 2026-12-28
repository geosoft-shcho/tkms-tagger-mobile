import '../entities/annotation.dart';
import '../entities/interview.dart';
import '../entities/source_file.dart';

/// 앱 폴더로 복사해 올 파일
class NewFile {
  final String name;
  final Stream<List<int>> Function() read;
  final bool isCapturedInApp;

  const NewFile({required this.name, required this.read, this.isCapturedInApp = false});
}

class StorageUsage {
  final int fileCount;
  final int byteCount;

  const StorageUsage({required this.fileCount, required this.byteCount});
}

/// 기기 보관. 사용자별 폴더에 인터뷰 정보, 원본, 답변을 함께 둔다.
abstract class InterviewRepository {
  /// 사용자의 인터뷰를 읽는다. 처음이면 샘플을 채운다.
  Future<List<Interview>> open(String userId);

  /// [saved]를 저장한 뒤 [removedIds]를 목록에서 뺀다. 파일이 다른 인터뷰로 옮겨졌으면 폴더도 함께 옮긴다.
  Future<void> commit({List<Interview> saved = const [], List<String> removedIds = const []});

  Future<void> importSource({required String sessionId, required SourceFile file, required NewFile content});

  /// 녹화한 임시 파일을 답변 폴더로 옮기고 저장된 파일 이름을 돌려준다.
  Future<String> storeAnswer({
    required String sessionId,
    required String annotationId,
    required String temporaryPath,
  });

  /// 답변 파일을 앱 밖에 사본으로 둔다. 영상은 갤러리, 음성은 파일 앱. 실패하면 false
  Future<bool> saveAnswerCopy(String sessionId, String mediaFileName, RecordMode mode);

  Future<void> deleteSources(Interview interview);

  Future<StorageUsage> measureUsage();

  String sourcePath(String sessionId, SourceFile file);

  String answerPath(String sessionId, String mediaFileName);
}
