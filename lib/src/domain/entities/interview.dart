import 'annotation.dart';
import 'source_file.dart';

enum InterviewStatus {
  unset('미설정'),
  ready('준비됨'),
  tagging('태깅 중'),
  queued('전송 대기'),
  sent('전송 완료'),
  failed('전송 실패');

  final String label;

  const InterviewStatus(this.label);

  bool get isSending => this == queued || this == sent || this == failed;
}

/// 인터뷰 하나에 하나인 값
class InterviewInfo {
  final String title;

  /// 사용자가 제목을 고친 뒤에는 자동으로 바꾸지 않는다.
  final bool isTitleEdited;
  final String subject;
  final String situation;
  final String job;
  final String interviewer;
  final List<String> interviewees;
  final List<String> keywords;

  const InterviewInfo({
    required this.title,
    this.isTitleEdited = false,
    this.subject = '',
    this.situation = '',
    this.job = '',
    this.interviewer = '',
    this.interviewees = const [],
    this.keywords = const [],
  });

  bool get isComplete =>
      title.trim().isNotEmpty && interviewer.trim().isNotEmpty && interviewees.isNotEmpty;

  InterviewInfo copyWith({
    String? title,
    bool? isTitleEdited,
    String? subject,
    String? situation,
    String? job,
    String? interviewer,
    List<String>? interviewees,
    List<String>? keywords,
  }) =>
      InterviewInfo(
        title: title ?? this.title,
        isTitleEdited: isTitleEdited ?? this.isTitleEdited,
        subject: subject ?? this.subject,
        situation: situation ?? this.situation,
        job: job ?? this.job,
        interviewer: interviewer ?? this.interviewer,
        interviewees: interviewees ?? this.interviewees,
        keywords: keywords ?? this.keywords,
      );
}

/// 인터뷰 하나는 파일 여러 개를 묶는다. [files]의 순서가 묻는 순서다. 파일 없이 만들어 나중에 더할 수도 있다.
class Interview {
  final String id;
  final InterviewInfo info;
  final List<SourceFile> files;

  /// 파일이 없을 때 준비한 질문. 첫 파일을 더하면 그 파일로 옮기고 비운다.
  final List<ExpectedQuestion> draftQuestions;
  final InterviewStatus status;
  final DateTime preparedAt;
  final DateTime? interviewedAt;

  /// 보낼 때마다 올린다. 서버는 가장 높은 것을 쓴다.
  final int revision;

  const Interview({
    required this.id,
    required this.info,
    required this.files,
    required this.preparedAt,
    this.draftQuestions = const [],
    this.status = InterviewStatus.unset,
    this.interviewedAt,
    this.revision = 0,
  });

  List<Annotation> get annotations => [for (final file in files) ...file.annotations];

  /// 목록의 날짜. 인터뷰하기 전에는 준비한 날이다.
  DateTime get date => interviewedAt ?? preparedAt;

  bool get hasMultipleFiles => files.length > 1;

  bool get isDownloaded => files.every((f) => f.isDownloaded);

  bool get hasServerFile => files.any((f) => f.origin == FileOrigin.server);

  /// 답변이 있거나 전송한 인터뷰의 파일은 바꿀 수 없다.
  bool get canReplaceFile => annotations.isEmpty && !status.isSending;

  int get remainingQuestionCount => files.fold(0, (sum, f) => sum + f.remainingQuestionCount);

  /// 카드와 화면에 보이는 이름. 파일이 하나면 파일명을 쓴다.
  String get displayName => files.length == 1 ? files.first.name : info.title;

  /// `동영상 1, PDF 1, 이미지 1`
  String get typeSummary => [
        for (final type in MediaType.values)
          if (files.any((f) => f.type == type))
            '${type.label} ${files.where((f) => f.type == type).length}',
      ].join(', ');

  SourceFile? findFile(String? fileId) => files.where((f) => f.id == fileId).firstOrNull;

  /// 세션 안에서 겹치지 않는 다음 답변 ID
  String get nextAnnotationId {
    final numbers = annotations.map((a) => int.tryParse(a.id.split('_').last) ?? 0);
    final next = numbers.fold(0, (max, n) => n > max ? n : max) + 1;
    return 'TAG_${next.toString().padLeft(2, '0')}';
  }

  Interview replaceFile(SourceFile file) =>
      copyWith(files: [for (final f in files) f.id == file.id ? file : f]);

  Interview copyWith({
    InterviewInfo? info,
    List<SourceFile>? files,
    List<ExpectedQuestion>? draftQuestions,
    InterviewStatus? status,
    DateTime? interviewedAt,
    int? revision,
  }) =>
      Interview(
        id: id,
        info: info ?? this.info,
        files: files ?? this.files,
        draftQuestions: draftQuestions ?? this.draftQuestions,
        preparedAt: preparedAt,
        status: status ?? this.status,
        interviewedAt: interviewedAt ?? this.interviewedAt,
        revision: revision ?? this.revision,
      );
}
