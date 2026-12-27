import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/presentation/core/preview/device_preview.dart';
import 'package:tkms_tagger/src/presentation/core/preview/screen_orientations.dart';

void main() {
  late Size appSize;

  Future<void> pump(WidgetTester tester, Size window) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = window;
    addTearDown(tester.view.reset);
    addTearDown(() => previewOrientations.value = const []);
    await tester.pumpWidget(DevicePreview(
      child: Builder(builder: (context) {
        appSize = MediaQuery.sizeOf(context);
        return const SizedBox.expand();
      }),
    ));
  }

  testWidgets('넓은 창에서는 고른 기기 크기로 보여주고 돌릴 수 있다', (tester) async {
    await pump(tester, const Size(1400, 1000));
    expect(appSize, PreviewDevice.phone.size);
    await tester.tap(find.text('태블릿'));
    await tester.pump();
    expect(appSize, PreviewDevice.tablet.size);
    await tester.tap(find.text('회전'));
    await tester.pump();
    // 버튼이 눌린 모양을 되돌리는 시간
    await tester.pump(const Duration(seconds: 1));
    expect(appSize, PreviewDevice.tablet.size.flipped);
    expect(tester.takeException(), isNull);
  });

  testWidgets('앱이 허용한 방향을 따른다', (tester) async {
    await pump(tester, const Size(1400, 1000));
    previewOrientations.value = const [DeviceOrientation.portraitUp];
    await tester.pump();
    await tester.tap(find.text('회전'));
    await tester.pump();
    expect(appSize, PreviewDevice.phone.size, reason: '세로로 고정한 화면');
    previewOrientations.value = const [DeviceOrientation.landscapeLeft];
    await tester.pump();
    expect(appSize, PreviewDevice.phone.size.flipped, reason: '전체 화면');
  });

  testWidgets('좁은 창에서는 틀 없이 보여준다', (tester) async {
    await pump(tester, const Size(400, 800));
    expect(appSize, const Size(400, 800));
    expect(find.text('회전'), findsNothing);
  });
}
