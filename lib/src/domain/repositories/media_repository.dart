import '../entities/source_file.dart';

abstract class MediaRepository {
  /// 서버 원본을 기기에 받는다. 진행률(0~1)을 알린다.
  Stream<double> download({required String sessionId, required SourceFile file});
}
