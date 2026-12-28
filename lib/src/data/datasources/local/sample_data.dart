import '../../../domain/entities/annotation.dart';
import '../../../domain/entities/asset.dart';
import '../../../domain/entities/interview.dart';
import '../../../domain/entities/roi.dart';
import '../../../domain/entities/source_file.dart';
import '../../../domain/entities/sync_event.dart';

typedef _Sample = ({
  String name,
  FileOrigin origin,
  String subject,
  String job,
  String interviewee,
  String interviewer,
  List<String> tags,
  int daysAgo,
  InterviewStatus status,
  bool isDownloaded,
});

/// 처음 로그인한 사용자에게 보여줄 가상의 인터뷰. 인물과 작업은 모두 가상이다.
class SampleData {
  static const String ANSWER_ASSET = 'assets/sample/answer.mp4';
  static const String ANSWER_FILE_NAME = 'sample_answer.mp4';
  static const int ANSWER_DURATION_MS = 17000;
  static const int BUNDLED_SAMPLE_COUNT = 3;
  static const String _PORTRAIT_FILE_NAME = '탱크용접_작업영상.mp4';
  static const String _TRANSCRIPT =
      '갭이 벌어지면 쇳물이 아래로 처집니다. 그래서 토치를 조금 눕히고 폭을 넓혀 줍니다.';

  static const FileOrigin _local = FileOrigin.local;
  static const FileOrigin _server = FileOrigin.server;

  /// 마지막 [BUNDLED_SAMPLE_COUNT]개는 인터뷰 하나로 묶는다.
  static const List<_Sample> _SAMPLES = [
    (name: 'EX006_루트패스_용융풀_01.mp4', origin: _local, subject: '초층 처짐 방지', job: 'EX006_01-LD-C', interviewee: '김명장', interviewer: '이엔지니어', tags: ['#6G용접', '#초층보정'], daysAgo: 0, status: InterviewStatus.ready, isDownloaded: true),
    (name: 'EX006_루트패스_용융풀_02.mp4', origin: _server, subject: '초층 처짐 방지', job: 'EX006_01-LD-C', interviewee: '', interviewer: '이엔지니어', tags: ['#6G용접'], daysAgo: 0, status: InterviewStatus.unset, isDownloaded: false),
    (name: '배관_취부단차_점검.jpg', origin: _local, subject: '취부 단차 판단', job: 'EX007_02-FT', interviewee: '', interviewer: '이엔지니어', tags: ['#취부'], daysAgo: 0, status: InterviewStatus.unset, isDownloaded: true),
    (name: '블록조립_용접순서도.pdf', origin: _server, subject: '변형 최소화 순서', job: 'BL112_03-AS', interviewee: '박명장', interviewer: '최엔지니어', tags: ['#변형', '#블록조립'], daysAgo: 2, status: InterviewStatus.ready, isDownloaded: true),
    (name: '필렛용접_비드외관.jpg', origin: _local, subject: '비드 외관 판정', job: 'EX010_01-VT', interviewee: '김명장', interviewer: '최엔지니어', tags: ['#외관검사'], daysAgo: 2, status: InterviewStatus.sent, isDownloaded: true),
    (name: '곡가공_선상가열.mp4', origin: _local, subject: '가열선 간격', job: 'HF201_01-LH', interviewee: '정명장', interviewer: '최엔지니어', tags: ['#곡가공', '#변형'], daysAgo: 3, status: InterviewStatus.tagging, isDownloaded: true),
    (name: '작업일지_6G시험편.txt', origin: _local, subject: '시험편 조건', job: 'EX006_02-QT', interviewee: '', interviewer: '이엔지니어', tags: ['#6G용접'], daysAgo: 3, status: InterviewStatus.unset, isDownloaded: true),
    (name: '도장_막두께_불량.jpg', origin: _server, subject: '막두께 관리', job: 'PT330_01-CT', interviewee: '정명장', interviewer: '이엔지니어', tags: ['#도장'], daysAgo: 40, status: InterviewStatus.sent, isDownloaded: true),
    (name: '축정렬_다이얼게이지.mp4', origin: _server, subject: '축 정렬 감각', job: 'MC410_01-AL', interviewee: '박명장', interviewer: '최엔지니어', tags: ['#축정렬'], daysAgo: 40, status: InterviewStatus.sent, isDownloaded: true),
    (name: '배관_아이소도면_A12.pdf', origin: _local, subject: '배관 간섭 회피', job: 'PP120_04-IS', interviewee: '', interviewer: '이엔지니어', tags: ['#도면'], daysAgo: 40, status: InterviewStatus.unset, isDownloaded: true),
    (name: '그라인딩_소리구분.mp4', origin: _local, subject: '연삭 소리 판단', job: 'EX011_01-GR', interviewee: '', interviewer: '이엔지니어', tags: [], daysAgo: 40, status: InterviewStatus.unset, isDownloaded: true),
    (name: '용접조건표_해설.txt', origin: _server, subject: '전류·전압 조정', job: '', interviewee: '', interviewer: '최엔지니어', tags: ['#6G용접', '#조건'], daysAgo: 40, status: InterviewStatus.unset, isDownloaded: false),
    (name: _PORTRAIT_FILE_NAME, origin: _local, subject: '탱크 모서리 용접', job: 'TK205_01-LD', interviewee: '정명장', interviewer: '이엔지니어', tags: ['#탱크'], daysAgo: 0, status: InterviewStatus.ready, isDownloaded: true),
    (name: '탱크용접_시공도면.pdf', origin: _local, subject: '탱크 모서리 용접', job: 'TK205_01-LD', interviewee: '정명장', interviewer: '이엔지니어', tags: ['#탱크'], daysAgo: 0, status: InterviewStatus.ready, isDownloaded: true),
    (name: '탱크용접_비드사진.jpg', origin: _local, subject: '탱크 모서리 용접', job: 'TK205_01-LD', interviewee: '정명장', interviewer: '이엔지니어', tags: ['#탱크'], daysAgo: 0, status: InterviewStatus.ready, isDownloaded: true),
  ];

  static const List<ExpectedQuestion> _DEFAULT_QUESTIONS = [
    ExpectedQuestion('갭이 넓어지는 시점에 토치 각도를 왜 눕혔나요?', position: 15000),
    ExpectedQuestion('쇳물이 처지기 직전에 무엇을 보고 알아채나요?', position: 34000),
  ];

  static const List<ExpectedQuestion> _BUNDLED_QUESTIONS = [
    ExpectedQuestion('갭이 넓어지는 시점에 토치 각도를 왜 눕혔나요?', position: 15000),
    ExpectedQuestion('이 치수에서 가장 조심할 곳은 어디인가요?', position: 1),
    ExpectedQuestion('이 비드는 합격인가요? 무엇을 보고 판단하나요?'),
  ];

  /// 서버 에셋 목록에만 있는 가상의 파일. 이름과 며칠 전에 고쳤는지
  static const List<(String, int)> _ASSET_SAMPLES = [
    ('EX006_루트패스_용융풀_03.mp4', 1),
    ('배관_용접부_방사선사진.jpg', 1),
    ('블록조립_치수검사표.pdf', 4),
    ('곡가공_가열선_배치도.pdf', 5),
    ('도장_표면처리_기준.txt', 7),
    ('축정렬_조정기록.txt', 9),
    ('탱크용접_코너부_근접.mp4', 12),
    ('필렛용접_각장측정.jpg', 20),
  ];

  static const Map<MediaType, int> _ASSET_SIZES_BY_TYPE = {
    MediaType.video: 48200000,
    MediaType.pdf: 2400000,
    MediaType.image: 1800000,
    MediaType.text: 12000,
  };

  const SampleData._();

  static bool isSample(SourceFile file) => file.id.startsWith('SAMPLE_');

  /// 서버 에셋 목록. 샘플 서버 원본은 ID가 같아 이미 목록에 있는 에셋이 된다.
  static List<Asset> assets(DateTime now) => [
        for (final (index, sample) in _SAMPLES.indexed)
          if (sample.origin == _server) _assetOf(_fileIdOf(index), sample.name, sample.daysAgo, now),
        for (final (index, (name, daysAgo)) in _ASSET_SAMPLES.indexed)
          _assetOf('SAMPLE_ASSET_${(index + 1).toString().padLeft(2, '0')}', name, daysAgo, now),
      ];

  static Asset _assetOf(String id, String name, int daysAgo, DateTime now) {
    final type = MediaType.fromFileName(name)!;
    return Asset(
      id: id,
      name: name,
      type: type,
      size: _ASSET_SIZES_BY_TYPE[type]!,
      updatedAt: now.subtract(Duration(days: daysAgo)),
    );
  }

  static String _fileIdOf(int index) => 'SAMPLE_${(index + 1).toString().padLeft(3, '0')}';

  static String assetOf(SourceFile file) => switch (file.type) {
        MediaType.video when file.name == _PORTRAIT_FILE_NAME => 'assets/sample/weld_port.mp4',
        MediaType.video => 'assets/sample/weld_land.mp4',
        MediaType.image => 'assets/sample/weld_bead.jpg',
        MediaType.pdf => 'assets/sample/drawing.pdf',
        MediaType.text => 'assets/sample/work_log.txt',
      };

  static List<Interview> create(DateTime now) {
    final singleCount = _SAMPLES.length - BUNDLED_SAMPLE_COUNT;
    final bundle = [
      for (var i = 0; i < BUNDLED_SAMPLE_COUNT; i++)
        _fileOf(singleCount + i, questions: [_BUNDLED_QUESTIONS[i]]),
    ];
    return [
      _interviewOf('SAMPLE_S_BUNDLE', _SAMPLES[singleCount], bundle, now),
      for (var i = 0; i < singleCount; i++)
        _interviewOf('SAMPLE_S_${i + 1}', _SAMPLES[i], [_fileOf(i, questions: _questionsOf(_SAMPLES[i]))], now),
    ];
  }

  static List<ExpectedQuestion> _questionsOf(_Sample sample) {
    if (sample.status == InterviewStatus.unset) return const [];
    if (MediaType.fromFileName(sample.name) == MediaType.video) return _DEFAULT_QUESTIONS;
    return [for (final q in _DEFAULT_QUESTIONS) ExpectedQuestion(q.text)];
  }

  static SourceFile _fileOf(int index, {required List<ExpectedQuestion> questions}) {
    final sample = _SAMPLES[index];
    final answerCount = switch (sample.status) {
      InterviewStatus.sent => questions.length,
      InterviewStatus.tagging => 1,
      _ => 0,
    };
    return SourceFile(
      id: _fileIdOf(index),
      name: sample.name,
      type: MediaType.fromFileName(sample.name)!,
      origin: sample.origin,
      isDownloaded: sample.isDownloaded,
      questions: questions,
      annotations: [
        for (var i = 0; i < answerCount; i++) _annotationOf(i, questions[i], sample.interviewee),
      ],
      defaults: FileDefaults(
        title: sample.name.replaceFirst(RegExp(r'\.\w+$'), '').replaceAll('_', ' '),
        subject: sample.subject,
        job: sample.job,
        interviewer: sample.interviewer,
        interviewees: [if (sample.interviewee.isNotEmpty) sample.interviewee],
        tags: sample.tags,
      ),
    );
  }

  static Annotation _annotationOf(int index, ExpectedQuestion question, String interviewee) {
    final startMs = question.position ?? 0;
    return Annotation(
      id: 'TAG_${(index + 1).toString().padLeft(2, '0')}',
      question: question.text,
      interviewee: interviewee,
      startMs: startMs,
      endMs: startMs + 12000,
      page: 1,
      rois: const [
        Roi(shape: RoiShape.rect, points: [RoiPoint(0.42, 0.42), RoiPoint(0.66, 0.72)]),
      ],
      mode: RecordMode.videoAudio,
      mediaFileName: ANSWER_FILE_NAME,
      durationMs: ANSWER_DURATION_MS,
      syncEvents: [
        SyncEvent(timeMs: 0, positionMs: startMs, isPlaying: true, rate: 1, roiCount: 1),
        SyncEvent(timeMs: 12000, positionMs: startMs + 12000, isPlaying: false, rate: 1, roiCount: 1),
      ],
      transcript: _TRANSCRIPT,
      transcriptStatus: TranscriptStatus.done,
    );
  }

  static Interview _interviewOf(String id, _Sample sample, List<SourceFile> files, DateTime now) {
    final preparedAt = now.subtract(Duration(days: sample.daysAgo));
    final title = files.first.defaults.title;
    return Interview(
      id: id,
      files: files,
      status: sample.status,
      preparedAt: preparedAt,
      interviewedAt: files.any((f) => f.annotations.isNotEmpty) ? preparedAt : null,
      info: InterviewInfo(
        title: files.length > 1 ? '$title 외 ${files.length - 1}개' : title,
        subject: sample.subject,
        job: sample.job,
        interviewer: sample.interviewer,
        interviewees: files.first.defaults.interviewees,
        tags: sample.tags,
      ),
    );
  }
}
