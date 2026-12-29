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

/// CARO 인과 범위 코드. 명장의 발화에 어떤 논리 요소가 들어가는지 나타낸다.
enum CaroCode {
  context('C', '조건', 'Context', '배관 규격, 루트 갭, 단차, 계측 환경 등 작업 조건'),
  action('A', '조치', 'Action', '전류·전압 조정, 위빙 폭·속도 변경, 패스 분할 등 제어 행위'),
  reasoning('R', '근거', 'Reasoning', '왜 그렇게 판단하고 조치했는지에 대한 물리적·경험적 근거'),
  outcome('O', '결과', 'Outcome', '비드 외관, 오목 비드 결함, PT·UT 합격 여부 등 품질 결과');

  final String letter;
  final String label;
  final String englishName;
  final String description;

  const CaroCode(this.letter, this.label, this.englishName, this.description);

  /// `C 조건`
  String get title => '$letter $label';
}

class ExpectedQuestion {
  final String text;

  /// 동영상은 밀리초, 문서는 쪽이나 문단(1부터)
  final int? position;

  /// [CaroCode]의 글자를 고른 순서대로 이어 붙인 값. 글자마다 한 번만 들어가고, 고르지 않았으면 비어 있다. 예: `CAR`
  final String caroOrder;

  const ExpectedQuestion(this.text, {this.position, this.caroOrder = ''});
}

/// 파일을 인터뷰에서 뺄 때 되돌릴 원래 정보
class FileDefaults {
  final String title;
  final String subject;
  final String job;
  final String interviewer;
  final List<String> interviewees;

  const FileDefaults({
    required this.title,
    this.subject = '',
    this.job = '',
    this.interviewer = '',
    this.interviewees = const [],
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
