import '../../domain/entities/upload.dart';

class UploadModel {
  const UploadModel._();

  static Map<String, dynamic> toJson(Upload upload) => {
        'key': upload.key,
        'upload_id': upload.uploadId,
        'kind': upload.kind.name,
        'session_id': upload.sessionId,
        'file_id': upload.fileId,
        'annotation_id': upload.annotationId,
        'path': upload.path,
        'size': upload.size,
        'crc32': upload.crc32,
        'status': upload.status.name,
        'is_restarted': upload.isRestarted,
      };

  static Upload toDomain(Map<String, dynamic> json) => Upload(
        key: json['key'] as String,
        uploadId: json['upload_id'] as String,
        kind: UploadKind.values.byName(json['kind'] as String),
        sessionId: json['session_id'] as String,
        fileId: json['file_id'] as String,
        annotationId: json['annotation_id'] as String,
        path: json['path'] as String,
        size: json['size'] as int,
        crc32: json['crc32'] as int,
        status: UploadStatus.values.byName(json['status'] as String),
        isRestarted: json['is_restarted'] as bool,
      );
}
