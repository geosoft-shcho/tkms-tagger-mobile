import '../entities/interview.dart';
import '../entities/simulated_case.dart';
import '../entities/upload.dart';

abstract class TransferRepository {
  /// 닫힌 동안의 결과를 받아 오고, 끝나지 않은 전송을 이어 간다.
  Future<void> open({required String userId, required String createdBy});

  List<Upload> get uploads;

  Stream<void> get changes;

  /// 최근 전송 속도 (초당 바이트)
  Stream<int> get speeds;

  Future<void> enqueueSource({required String sessionId, required String fileId, required String extension});

  Future<void> enqueueAnswer({
    required String sessionId,
    required String fileId,
    required String annotationId,
    required String mediaFileName,
  });

  Future<void> enqueueManifest(Interview interview);

  /// 거부된 파일을 새 업로드로 처음부터 다시 올린다.
  Future<void> retryRejected(String sessionId);

  /// 멈춰 있는 전송을 이어서 올린다.
  Future<void> resumeWaiting();

  Future<void> discard(bool Function(Upload upload) test);

  /// 서버로 보낼 세션 정보
  String encodeManifest(Interview interview);

  Future<void> simulate(SimulatedCase simulation);
}
