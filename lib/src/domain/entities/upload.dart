enum UploadKind { source, answer, manifest }

enum UploadStatus { waiting, uploading, done, rejected }

/// 파일 하나의 전송 기록. [key]는 같은 파일이면 항상 같고, [uploadId]는 처음부터 다시 올릴 때 바뀐다.
class Upload {
  final String key;
  final String uploadId;
  final UploadKind kind;
  final String sessionId;
  final String fileId;
  final String annotationId;

  /// 사용자 폴더 기준 상대 경로
  final String path;
  final int size;
  final int crc32;
  final UploadStatus status;
  final double progress;

  /// 보관 기간이 지나 처음부터 다시 올리는 중인지
  final bool isRestarted;

  const Upload({
    required this.key,
    required this.uploadId,
    required this.kind,
    required this.sessionId,
    required this.path,
    this.fileId = '',
    this.annotationId = '',
    this.size = 0,
    this.crc32 = 0,
    this.status = UploadStatus.waiting,
    this.progress = 0,
    this.isRestarted = false,
  });

  static String sourceKey(String fileId) => 'source:$fileId';

  static String answerKey(String sessionId, String mediaFileName) => 'answer:$sessionId:$mediaFileName';

  static String manifestKey(String sessionId, int revision) => 'manifest:$sessionId:$revision';

  bool get isPending => status == UploadStatus.waiting || status == UploadStatus.uploading;

  Upload copyWith({String? uploadId, UploadStatus? status, double? progress, bool? isRestarted}) => Upload(
        key: key,
        uploadId: uploadId ?? this.uploadId,
        kind: kind,
        sessionId: sessionId,
        fileId: fileId,
        annotationId: annotationId,
        path: path,
        size: size,
        crc32: crc32,
        status: status ?? this.status,
        progress: progress ?? this.progress,
        isRestarted: isRestarted ?? this.isRestarted,
      );
}
