import 'annotation.dart';

enum MediaType {
  video('동영상'),
  pdf('PDF'),
  image('이미지'),
  text('텍스트');

  final String label;

  const MediaType(this.label);

  bool get isDocument => this == pdf || this == text;

  /// 문서 위치의 단위
  String get pageUnit => this == text ? '문단' : '쪽';

  static const Map<String, MediaType> TYPES_BY_EXTENSION = {
    'mp4': video,
    'mov': video,
    'jpg': image,
    'jpeg': image,
    'png': image,
    'pdf': pdf,
    'txt': text,
  };

  static MediaType? fromFileName(String fileName) {
    final dotIndex = fileName.lastIndexOf('.');
    return dotIndex < 0 ? null : TYPES_BY_EXTENSION[fileName.substring(dotIndex + 1).toLowerCase()];
  }
}

enum FileOrigin { local, server }

class ExpectedQuestion {
  final String text;

  /// 동영상은 밀리초, 문서는 쪽이나 문단(1부터)
  final int? position;

  const ExpectedQuestion(this.text, {this.position});
}

/// 파일을 인터뷰에서 뺄 때 되돌릴 원래 정보
class FileDefaults {
  final String title;
  final String subject;
  final String job;
  final String interviewer;
  final List<String> interviewees;
  final List<String> tags;

  const FileDefaults({
    required this.title,
    this.subject = '',
    this.job = '',
    this.interviewer = '',
    this.interviewees = const [],
    this.tags = const [],
  });
}

class SourceFile {
  static const String DEFAULT_QUESTION = '자유롭게 설명해 주세요';

  final String id;
  final String name;
  final MediaType type;
  final FileOrigin origin;
  final bool isDownloaded;
  final bool isCapturedInApp;

  /// 가로 / 세로. 처음 열 때 읽어 저장한다.
  final double? aspectRatio;
  final List<ExpectedQuestion> questions;
  final List<Annotation> annotations;
  final FileDefaults defaults;

  const SourceFile({
    required this.id,
    required this.name,
    required this.type,
    required this.defaults,
    this.origin = FileOrigin.local,
    this.isDownloaded = true,
    this.isCapturedInApp = false,
    this.aspectRatio,
    this.questions = const [],
    this.annotations = const [],
  });

  /// 실제로 묻는 질문. 준비한 질문이 없으면 기본 질문 하나를 묻는다.
  List<ExpectedQuestion> get askedQuestions =>
      questions.isEmpty ? const [ExpectedQuestion(DEFAULT_QUESTION)] : questions;

  /// 한 사람이라도 답하면 답변한 질문으로 본다.
  bool isAnswered(String question) => annotations.any((a) => a.question == question);

  int get remainingQuestionCount => askedQuestions.where((q) => !isAnswered(q.text)).length;

  int get firstUnansweredIndex {
    final index = askedQuestions.indexWhere((q) => !isAnswered(q.text));
    return index < 0 ? 0 : index;
  }

  Annotation? findAnswer(String question, String interviewee) =>
      annotations.where((a) => a.question == question && a.interviewee == interviewee).firstOrNull;

  /// 회전값까지 반영해 세로가 더 긴 동영상
  bool get isPortraitVideo => type == MediaType.video && (aspectRatio ?? 1) < 1;

  String get extension => name.contains('.') ? name.split('.').last.toLowerCase() : '';

  SourceFile copyWith({
    String? name,
    bool? isDownloaded,
    double? aspectRatio,
    List<ExpectedQuestion>? questions,
    List<Annotation>? annotations,
  }) =>
      SourceFile(
        id: id,
        name: name ?? this.name,
        type: type,
        defaults: defaults,
        origin: origin,
        isDownloaded: isDownloaded ?? this.isDownloaded,
        isCapturedInApp: isCapturedInApp,
        aspectRatio: aspectRatio ?? this.aspectRatio,
        questions: questions ?? this.questions,
        annotations: annotations ?? this.annotations,
      );
}
