import 'dart:math';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/domain/entities/annotation.dart';
import 'package:tkms_tagger/src/domain/entities/interview.dart';
import 'package:tkms_tagger/src/presentation/core/themes/app_theme.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/status_badge.dart';
import 'package:tkms_tagger/src/presentation/navigation/app_coordinator.dart';

import '../support/app_harness.dart';

double _contrastOf(Color a, Color b) {
  final luminances = [a.computeLuminance(), b.computeLuminance()];
  return (luminances.reduce(max) + 0.05) / (luminances.reduce(min) + 0.05);
}

void main() {
  for (final (name, p) in [('밝은 화면', AppPalette.LIGHT), ('어두운 화면', AppPalette.DARK)]) {
    test('$name: 글자는 4.5:1, 조작 요소 테두리는 3:1 이상이다', () {
      final texts = {
        '본문/면': (p.ink, p.surface),
        '본문/바탕': (p.ink, p.canvas),
        '본문/옅은 바탕': (p.ink, p.neutralSoft),
        '본문/통신 띠': (p.ink, p.warningSoft),
        '보조/면': (p.sub, p.surface),
        '보조/바탕': (p.sub, p.canvas),
        '보조/옅은 바탕': (p.sub, p.neutralSoft),
        '대표/면': (p.primary, p.surface),
        '대표/바탕': (p.primary, p.canvas),
        '대표/옅은 대표': (p.primary, p.primarySoft),
        '대표 버튼': (p.onPrimary, p.primary),
        '녹화 버튼': (p.onRecording, p.recording),
        '오류/면': (p.recording, p.surface),
        '오류 배지': (p.recording, p.recordingSoft),
        '완료 배지': (p.success, p.successSoft),
        '대기 배지': (p.warning, p.warningSoft),
        '주의/면': (p.warning, p.surface),
        '안내 띠': (p.surface, p.ink),
        '영상 위 글자': (p.onMedia, p.letterbox),
        '녹화 배지': (p.onMedia, AppPalette.LIGHT.recording),
      };
      for (final MapEntry(key: pair, value: (a, b)) in texts.entries) {
        expect(_contrastOf(a, b), greaterThanOrEqualTo(4.5), reason: pair);
      }
      expect(_contrastOf(p.lineStrong, p.surface), greaterThanOrEqualTo(3));
      expect(_contrastOf(p.lineStrong, p.canvas), greaterThanOrEqualTo(3));
    });
  }

  testWidgets('상태 6종은 서로 다른 아이콘과 이름을 함께 보여준다', (tester) async {
    await tester.pumpWidget(FluentApp(
      theme: createAppTheme(Brightness.light),
      home: Column(children: [for (final status in InterviewStatus.values) StatusBadge.interview(status)]),
    ));
    for (final status in InterviewStatus.values) {
      expect(find.text(status.label), findsOneWidget);
    }
    final icons = tester.widgetList<Icon>(find.byType(Icon)).map((i) => i.icon).toSet();
    expect(icons, hasLength(InterviewStatus.values.length));
  });

  appTest('자막에는 샘플 배지가 붙는다', (app) async {
    await app.start();
    await app.open(AppStep.studio);
    await app.record();
    app.transfer.finish((_) => true);
    await app.open(AppStep.replay);
    await app.settle(const Duration(seconds: 5));
    final annotation = app.interviewUseCases.openInterview!.annotations.first;
    expect(annotation.transcriptStatus, TranscriptStatus.done);
    expect(find.widgetWithText(StatusBadge, '샘플'), findsOneWidget);
  });

  appTest('조건에 맞는 인터뷰가 없으면 조건을 지워 목록으로 돌아간다', (app) async {
    await app.start();
    await app.tester.enterText(find.byType(TextBox).first, '없는 단어');
    await app.settle();
    await app.tapText('검색어와 필터 지우기');
    expect(find.text('조건에 맞는 인터뷰가 없습니다'), findsNothing);
    expect(app.tester.widget<TextBox>(find.byType(TextBox).first).controller!.text, isEmpty);
  });

  for (final (name, size, scale) in [
    ('폰', const Size(360, 800), AppTypeScale.phone),
    ('태블릿 세로', const Size(800, 1280), AppTypeScale.tablet),
    ('태블릿 가로', const Size(1280, 800), AppTypeScale.tablet),
  ]) {
    appTest('$name 화면은 크기에 맞는 글자를 쓴다', (app) async {
      await app.start(size: size);
      final context = app.tester.element(find.byType(TextBox).first);
      expect(context.typography.body!.fontSize, scale.body.$1);
      expect(context.typography.body!.fontFamily, AppTextStyles.FONT_FAMILY);
      expect(context.navStyle.fontSize, scale.nav.$1);
    });
  }

  test('본문은 16 이상, 아이콘 버튼 이름은 13 이상이다', () {
    for (final scale in AppTypeScale.values) {
      expect(scale.body.$1, greaterThanOrEqualTo(16));
      expect(scale.label.$1, greaterThanOrEqualTo(13));
    }
  });
}
