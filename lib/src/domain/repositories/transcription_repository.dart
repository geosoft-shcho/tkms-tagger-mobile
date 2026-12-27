class TranscriptionException implements Exception {
  const TranscriptionException();
}

abstract class TranscriptionRepository {
  /// 올라간 답변의 자막을 받는다. 만들지 못하면 [TranscriptionException]을 던진다.
  Future<String> fetchTranscript({required String sessionId, required String annotationId});
}
