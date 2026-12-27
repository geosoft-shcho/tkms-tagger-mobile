import 'roi.dart';
import 'sync_event.dart';

enum RecordMode { videoAudio, audio }

enum TranscriptStatus { pending, done, failed }

/// 답변 하나 = 태그 하나. 질문과 답변자로 구분한다.
class Annotation {
  final String id;
  final String question;
  final String interviewee;
  final int startMs;
  final int endMs;

  /// 문서의 쪽이나 문단(1부터). 동영상과 이미지는 1이다.
  final int page;
  final List<Roi> rois;
  final RecordMode mode;
  final String mediaFileName;
  final int durationMs;
  final List<SyncEvent> syncEvents;
  final String transcript;
  final TranscriptStatus transcriptStatus;

  /// 사람이 고친 자막은 STT 결과로 덮어쓰지 않는다.
  final bool isTranscriptEdited;

  const Annotation({
    required this.id,
    required this.question,
    required this.interviewee,
    required this.startMs,
    required this.endMs,
    required this.page,
    required this.rois,
    required this.mode,
    required this.mediaFileName,
    required this.durationMs,
    required this.syncEvents,
    this.transcript = '',
    this.transcriptStatus = TranscriptStatus.pending,
    this.isTranscriptEdited = false,
  });

  Annotation copyWith({
    String? transcript,
    TranscriptStatus? transcriptStatus,
    bool? isTranscriptEdited,
  }) =>
      Annotation(
        id: id,
        question: question,
        interviewee: interviewee,
        startMs: startMs,
        endMs: endMs,
        page: page,
        rois: rois,
        mode: mode,
        mediaFileName: mediaFileName,
        durationMs: durationMs,
        syncEvents: syncEvents,
        transcript: transcript ?? this.transcript,
        transcriptStatus: transcriptStatus ?? this.transcriptStatus,
        isTranscriptEdited: isTranscriptEdited ?? this.isTranscriptEdited,
      );
}
