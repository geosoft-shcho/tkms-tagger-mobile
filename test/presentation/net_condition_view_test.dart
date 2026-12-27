import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/domain/entities/net_condition.dart';
import 'package:tkms_tagger/src/domain/entities/simulated_case.dart';
import 'package:tkms_tagger/src/presentation/core/net_condition_texts.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/net_banner.dart';
import 'package:tkms_tagger/src/presentation/navigation/app_coordinator.dart';

import '../support/app_harness.dart';

/// 4개 화면 × 통신 상황 8가지
void main() {
  for (final simulation in SimulatedCase.values.where(
    (s) => s == SimulatedCase.normal || s.condition != null,
  )) {
    appTest('${simulation.label}: 4개 화면의 통신 띠와 문구', (app) async {
      await app.start();
      await app.open(AppStep.studio);
      await app.record();
      app.transfer.finish((_) => simulation == SimulatedCase.normal);
      await app.simulate(simulation);
      final condition = simulation.condition ?? NetCondition.normal;
      final title = NetConditionTexts.of(condition)?.title;
      for (final step in AppStep.values) {
        app.coordinator.go(step);
        await app.settle();
        expect(app.tester.takeException(), isNull);
        if (title == null) {
          for (final word in ['통신', '연결', '끊', '기기에 저장', '올리고', '앱을 닫아도', '기기에 있음', '받기 필요']) {
            expect(find.textContaining(word).hitTestable(), findsNothing, reason: '${step.label}: $word');
          }
          expect(
            find.descendant(of: find.byType(NetBanner), matching: find.byType(Text)).hitTestable(),
            findsNothing,
          );
        } else {
          expect(
            find.descendant(of: find.byType(NetBanner), matching: find.textContaining(title, findRichText: true))
                .hitTestable(),
            findsOneWidget,
            reason: step.label,
          );
        }
      }
      expect(find.text(condition.isBlocked ? '전송 예약하기' : 'TKMS로 보내기'), findsOneWidget);
    });
  }

  appTest('통신이 끊기면 받지 않은 서버 파일은 열 수 없다고 알린다', (app) async {
    await app.start(size: const Size(360, 4000));
    await app.simulate(SimulatedCase.offline);
    expect(find.textContaining('받기 필요'), findsWidgets);
    await app.tapText('EX006_루트패스_용융풀_02.mp4');
    expect(find.text('아직 받지 않은 파일입니다'), findsOneWidget);
  });

  appTest('느린 통신에서만 음성만 녹음을 권한다', (app) async {
    await app.start();
    await app.open(AppStep.studio);
    expect(find.text('음성만 녹음하면 더 빨리 전송됩니다.'), findsNothing);
    await app.simulate(SimulatedCase.slow);
    expect(find.text('음성만 녹음하면 더 빨리 전송됩니다.'), findsOneWidget);
  });
}
