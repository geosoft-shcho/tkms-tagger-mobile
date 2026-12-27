import '../../domain/repositories/transcription_repository.dart';
import '../datasources/remote/mock_server.dart';

/// 서버 STT를 흉내 내는 Mock
class TranscriptionRepositoryImpl implements TranscriptionRepository {
  static const Duration PROCESSING_TIME = Duration(seconds: 2);
  static const Duration RETRY_INTERVAL = Duration(seconds: 2);
  static const String SAMPLE_TRANSCRIPT = '샘플 자막입니다. 실제 앱에서는 음성 인식 결과가 표시됩니다.';

  final MockServer _server;

  TranscriptionRepositoryImpl(this._server);

  @override
  Future<String> fetchTranscript({required String sessionId, required String annotationId}) async {
    await Future<void>.delayed(PROCESSING_TIME);
    while (!await _server.isReachable()) {
      await Future<void>.delayed(RETRY_INTERVAL);
    }
    return SAMPLE_TRANSCRIPT;
  }
}
