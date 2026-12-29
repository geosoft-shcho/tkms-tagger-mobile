import 'dart:convert';

import '../../domain/entities/annotation.dart';
import '../../domain/entities/interview.dart';
import '../../domain/entities/roi.dart';
import '../../domain/entities/source_file.dart';
import '../../domain/entities/upload.dart';

/// 서버로 보내는 세션 정보. 기획서 3장의 구조와 필드 이름을 유지하고 필요한 필드를 더한다.
class SessionManifestModel {
  static const String SCHEMA_VERSION = '0.3-draft';

  const SessionManifestModel._();

  static String encode(Interview interview, {required String createdBy, required List<Upload> uploads}) =>
      const JsonEncoder.withIndent('  ').convert(toJson(interview, createdBy: createdBy, uploads: uploads));

  static Map<String, dynamic> toJson(
    Interview interview, {
    required String createdBy,
    required List<Upload> uploads,
  }) {
    final info = interview.info;
    return {
      'schema_version': SCHEMA_VERSION,
      'session_id': interview.id,
      'revision': interview.revision,
      'created_by': createdBy,
      'source_info': _sourceToJson(interview.files.first),
      'source_files': [
        for (final (index, file) in interview.files.indexed)
          {'order': index + 1, ..._sourceToJson(file), 'captured_in_app': file.isCapturedInApp},
      ],
      'metadata': {
        'title': info.title,
        'subject': info.subject,
        'situation': info.situation,
        'job': info.job,
        'interviewer': info.interviewer,
        'interviewee': info.interviewees.firstOrNull ?? '',
        'interviewees': info.interviewees,
        'prepared_at': _timestampOf(interview.preparedAt),
        'interviewed_at': interview.interviewedAt == null ? null : _timestampOf(interview.interviewedAt!),
        'tag_type': 'MANUAL',
        'keywords': info.keywords,
      },
      'expected_questions': [
        for (final file in interview.files)
          for (final question in file.askedQuestions)
            {
              'file_id': file.id,
              'question': question.text,
              'scope': question.caroOrder,
              'is_default': file.questions.isEmpty,
              if (file.type == MediaType.video) 'ref_ms': question.position,
              if (file.type.isDocument) 'ref_page': question.position,
            },
      ],
      'tacit_annotations': [
        for (final file in interview.files)
          for (final annotation in file.annotations) _annotationToJson(file, annotation),
      ],
      'uploads': [
        for (final upload in uploads)
          if (upload.kind != UploadKind.manifest)
            {
              'upload_id': upload.uploadId,
              'kind': upload.kind.name,
              'file_id': upload.fileId,
              if (upload.annotationId.isNotEmpty) 'annotation_id': upload.annotationId,
              'size': upload.size,
              'crc32': upload.crc32.toRadixString(16).padLeft(8, '0'),
            },
      ],
    };
  }

  static Map<String, dynamic> _sourceToJson(SourceFile file) => {
        'origin': file.origin == FileOrigin.server ? 'TKMS_SERVER' : 'LOCAL',
        'file_id': file.id,
        'file_name': file.name,
        'media_type': file.type.name.toUpperCase(),
      };

  static Map<String, dynamic> _annotationToJson(SourceFile file, Annotation annotation) => {
        'annotation_id': annotation.id,
        'file_id': file.id,
        'question': annotation.question,
        'interviewee': annotation.interviewee,
        'timeline': file.type == MediaType.video
            ? {'start_ms': annotation.startMs, 'end_ms': annotation.endMs}
            : null,
        'document_position': switch (file.type) {
          MediaType.pdf => {'page': annotation.page},
          MediaType.text => {'paragraph': annotation.page},
          MediaType.video || MediaType.image => null,
        },
        'screen_roi': [for (final roi in annotation.rois) _roiToJson(roi)],
        'expert_response': {
          'record_type': annotation.mode == RecordMode.audio ? 'AUDIO' : 'VIDEO_AUDIO',
          'media_file': annotation.mediaFileName,
          'duration_ms': annotation.durationMs,
          'transcript_status': annotation.transcriptStatus.name.toUpperCase(),
          'transcript': [
            if (annotation.transcript.isNotEmpty)
              {'start_ms': 0, 'end_ms': annotation.durationMs, 'text': annotation.transcript},
          ],
          'sync_events': [
            for (final event in annotation.syncEvents)
              {
                't_ms': event.timeMs,
                'type': 'STATE',
                'payload': {
                  'position_ms': event.positionMs,
                  'playing': event.isPlaying,
                  'rate': event.rate,
                  'roi_count': event.roiCount,
                },
              },
          ],
        },
      };

  /// 사각형은 `[x, y, w, h]`, 자유 곡선과 핀은 점 목록으로 보낸다.
  static Map<String, dynamic> _roiToJson(Roi roi) {
    if (roi.shape != RoiShape.rect) {
      return {
        'shape': roi.shape.name.toUpperCase(),
        'points': [for (final p in roi.points) [_round(p.x), _round(p.y)]],
      };
    }
    final topLeft = roi.points.first, bottomRight = roi.points.last;
    return {
      'shape': 'RECT',
      'normalized_bbox': [
        _round(topLeft.x),
        _round(topLeft.y),
        _round(bottomRight.x - topLeft.x),
        _round(bottomRight.y - topLeft.y),
      ],
    };
  }

  static double _round(double value) => (value * 10000).roundToDouble() / 10000;

  /// 시간대를 포함한 ISO 8601
  static String _timestampOf(DateTime time) {
    final local = time.toLocal();
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    String pad(int n) => n.abs().toString().padLeft(2, '0');
    final seconds = local.toIso8601String().split('.').first;
    return '$seconds$sign${pad(offset.inHours)}:${pad(offset.inMinutes.remainder(60))}';
  }
}
