import 'interview_repository.dart';

enum CaptureKind {
  photo('사진'),
  video('동영상');

  final String label;

  const CaptureKind(this.label);
}

/// 카메라 권한이 없어 촬영할 수 없음
class CaptureDeniedException implements Exception {
  const CaptureDeniedException();
}

/// 기기에서 파일을 고르거나 찍는다.
abstract class FileImportRepository {
  /// 취소하면 빈 목록. [onlyGallery]면 사진 보관함만 연다.
  Future<List<NewFile>> pickFiles({required bool onlyGallery});

  /// 찍은 파일을 [baseName]으로 바로 앱 폴더에 옮긴다. 취소하면 null
  Future<NewFile?> capture(CaptureKind kind, {required String baseName});

  /// 사용자의 촬영 폴더를 연다. 촬영 중 앱이 정리됐거나 묶기 전에 꺼졌을 때 남은 파일을 돌려준다.
  Future<List<NewFile>> open({required String userId, required String baseName});

  Future<void> deleteCapture(String name);

  /// 촬영 폴더의 [name]을 기기 갤러리 기본 위치에 복사한다. 권한이 없거나 실패하면 false
  Future<bool> saveToGallery(String name, CaptureKind kind);
}
