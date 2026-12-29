import '../../domain/entities/annotation.dart';
import '../../domain/entities/interview.dart';
import '../../domain/entities/roi.dart';
import '../../domain/entities/source_file.dart';
import '../../domain/entities/sync_event.dart';

/// 기기에 보관하는 `session.json`과 [Interview] 사이의 변환
class InterviewModel {
  const InterviewModel._();

  static Map<String, dynamic> toJson(Interview interview) => {
        'id': interview.id,
        'status': interview.status.name,
        'revision': interview.revision,
        'prepared_at': interview.preparedAt.toIso8601String(),
        'interviewed_at': interview.interviewedAt?.toIso8601String(),
        'info': _infoToJson(interview.info),
        'files': [for (final file in interview.files) _fileToJson(file)],
        'draft_questions': _questionsToJson(interview.draftQuestions),
      };

  static Interview toDomain(Map<String, dynamic> json) => Interview(
        id: json['id'] as String,
        status: InterviewStatus.values.byName(json['status'] as String),
        revision: json['revision'] as int,
        preparedAt: DateTime.parse(json['prepared_at'] as String),
        interviewedAt: DateTime.tryParse(json['interviewed_at'] as String? ?? ''),
        info: _infoToDomain(json['info'] as Map<String, dynamic>),
        files: [for (final file in _maps(json['files'])) _fileToDomain(file)],
        // 이전 빌드의 저장본에는 없다.
        draftQuestions: _questionsToDomain(json['draft_questions'] ?? const <Object?>[]),
      );

  static Map<String, dynamic> _infoToJson(InterviewInfo info) => {
        'title': info.title,
        'is_title_edited': info.isTitleEdited,
        'subject': info.subject,
        'situation': info.situation,
        'job': info.job,
        'interviewer': info.interviewer,
        'interviewees': info.interviewees,
        'keywords': info.keywords,
      };

  static InterviewInfo _infoToDomain(Map<String, dynamic> json) => InterviewInfo(
        title: json['title'] as String,
        isTitleEdited: json['is_title_edited'] as bool,
        subject: json['subject'] as String,
        situation: json['situation'] as String,
        job: json['job'] as String,
        interviewer: json['interviewer'] as String,
        interviewees: _strings(json['interviewees']),
        keywords: _strings(json['keywords']),
      );

  static Map<String, dynamic> _fileToJson(SourceFile file) => {
        'id': file.id,
        'name': file.name,
        'type': file.type.name,
        'origin': file.origin.name,
        'is_downloaded': file.isDownloaded,
        'is_captured_in_app': file.isCapturedInApp,
        'aspect_ratio': file.aspectRatio,
        'questions': _questionsToJson(file.questions),
        'annotations': [for (final a in file.annotations) _annotationToJson(a)],
        'defaults': {
          'title': file.defaults.title,
          'subject': file.defaults.subject,
          'job': file.defaults.job,
          'interviewer': file.defaults.interviewer,
          'interviewees': file.defaults.interviewees,
        },
      };

  static SourceFile _fileToDomain(Map<String, dynamic> json) {
    final defaults = json['defaults'] as Map<String, dynamic>;
    return SourceFile(
      id: json['id'] as String,
      name: json['name'] as String,
      type: MediaType.values.byName(json['type'] as String),
      origin: FileOrigin.values.byName(json['origin'] as String),
      isDownloaded: json['is_downloaded'] as bool,
      isCapturedInApp: json['is_captured_in_app'] as bool,
      aspectRatio: (json['aspect_ratio'] as num?)?.toDouble(),
      questions: _questionsToDomain(json['questions']),
      annotations: [for (final a in _maps(json['annotations'])) _annotationToDomain(a)],
      defaults: FileDefaults(
        title: defaults['title'] as String,
        subject: defaults['subject'] as String,
        job: defaults['job'] as String,
        interviewer: defaults['interviewer'] as String,
        interviewees: _strings(defaults['interviewees']),
      ),
    );
  }

  static List<Map<String, dynamic>> _questionsToJson(List<ExpectedQuestion> questions) => [
        for (final q in questions) {'text': q.text, 'position': q.position, 'caro_order': q.caroOrder},
      ];

  static List<ExpectedQuestion> _questionsToDomain(Object? json) => [
        for (final q in _maps(json))
          ExpectedQuestion(
            q['text'] as String,
            position: q['position'] as int?,
            // 이전 빌드의 저장본에는 없다.
            caroOrder: q['caro_order'] as String? ?? '',
          ),
      ];

  static Map<String, dynamic> _annotationToJson(Annotation a) => {
        'id': a.id,
        'question': a.question,
        'interviewee': a.interviewee,
        'start_ms': a.startMs,
        'end_ms': a.endMs,
        'page': a.page,
        'rois': [
          for (final roi in a.rois)
            {
              'shape': roi.shape.name,
              'points': [for (final p in roi.points) [p.x, p.y]],
            },
        ],
        'mode': a.mode.name,
        'media_file': a.mediaFileName,
        'duration_ms': a.durationMs,
        'sync_events': [
          for (final e in a.syncEvents)
            {
              't_ms': e.timeMs,
              'position_ms': e.positionMs,
              'playing': e.isPlaying,
              'rate': e.rate,
              'roi_count': e.roiCount,
            },
        ],
        'transcript': a.transcript,
        'transcript_status': a.transcriptStatus.name,
        'is_transcript_edited': a.isTranscriptEdited,
      };

  static Annotation _annotationToDomain(Map<String, dynamic> json) => Annotation(
        id: json['id'] as String,
        question: json['question'] as String,
        interviewee: json['interviewee'] as String,
        startMs: json['start_ms'] as int,
        endMs: json['end_ms'] as int,
        page: json['page'] as int,
        rois: [
          for (final roi in _maps(json['rois']))
            Roi(
              shape: RoiShape.values.byName(roi['shape'] as String),
              points: [
                for (final p in roi['points'] as List)
                  RoiPoint(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble()),
              ],
            ),
        ],
        mode: RecordMode.values.byName(json['mode'] as String),
        mediaFileName: json['media_file'] as String,
        durationMs: json['duration_ms'] as int,
        syncEvents: [
          for (final e in _maps(json['sync_events']))
            SyncEvent(
              timeMs: e['t_ms'] as int,
              positionMs: e['position_ms'] as int,
              isPlaying: e['playing'] as bool,
              rate: (e['rate'] as num).toDouble(),
              roiCount: e['roi_count'] as int,
            ),
        ],
        transcript: json['transcript'] as String,
        transcriptStatus: TranscriptStatus.values.byName(json['transcript_status'] as String),
        isTranscriptEdited: json['is_transcript_edited'] as bool,
      );

  static List<Map<String, dynamic>> _maps(Object? json) => (json! as List).cast<Map<String, dynamic>>();

  static List<String> _strings(Object? json) => (json! as List).cast<String>();
}
