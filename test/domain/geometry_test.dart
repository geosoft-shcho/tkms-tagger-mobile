import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/domain/entities/record_phase.dart';
import 'package:tkms_tagger/src/domain/entities/roi.dart';
import 'package:tkms_tagger/src/domain/entities/sync_event.dart';
import 'package:tkms_tagger/src/domain/entities/time_range.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/media_frame.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/pip_placement.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/swipe_area.dart';

void main() {
  group('구간', () {
    test('정하지 않으면 참조 위치부터 12초이고 영상 끝을 넘지 않는다', () {
      final range = TimeRange.initial(totalMs: 60000, fromMs: 15000);
      expect((range.startMs, range.endMs), (15000, 27000));
      final last = TimeRange.initial(totalMs: 60000, fromMs: 59900);
      expect((last.startMs, last.endMs), (59000, 60000));
    });

    test('손잡이를 끌어도, 여기부터·여기까지를 눌러도 시작점이 종료점보다 앞선다', () {
      final range = TimeRange.of(10000, 20000, 60000);
      for (final next in [
        range.dragStart(50000),
        range.dragEnd(0),
        range.startAt(40000),
        range.endAt(5000),
        range.startAt(60000),
        range.endAt(0),
      ]) {
        expect(next.endMs - next.startMs, greaterThanOrEqualTo(TimeRange.MIN_LENGTH_MS));
        expect(next.startMs, greaterThanOrEqualTo(0));
        expect(next.endMs, lessThanOrEqualTo(60000));
      }
    });
  });

  group('부위', () {
    test('사각형은 어느 방향으로 끌어도 왼쪽 위와 오른쪽 아래로 정리한다', () {
      final roi = Roi.fromStroke(RoiShape.rect, const [RoiPoint(0.8, 0.9), RoiPoint(0.2, 0.3)])!;
      expect(roi.points, const [RoiPoint(0.2, 0.3), RoiPoint(0.8, 0.9)]);
    });

    test('잘못 누른 것은 부위로 보지 않는다', () {
      expect(Roi.fromStroke(RoiShape.rect, const [RoiPoint(0.5, 0.5), RoiPoint(0.501, 0.9)]), isNull);
      expect(Roi.fromStroke(RoiShape.freehand, const [RoiPoint(0.5, 0.5)]), isNull);
      expect(Roi.fromStroke(RoiShape.point, const [RoiPoint(0.5, 0.5)]), isNotNull);
    });

    test('원본 비율을 지켜 틀에 맞춘다', () {
      expect(MediaFrame.fit(16 / 9, const Size(320, 400)), const Size(320, 180));
      final portrait = MediaFrame.fit(9 / 16, const Size(320, 180));
      expect(portrait.height, 180);
      expect(portrait.width, closeTo(101.25, 0.01));
    });

    test('카메라 화면은 부위를 가리지 않는 모서리로 가고, 오른쪽 위는 쓰지 않는다', () {
      const frame = Size(360, 202);
      Rect choose(List<Roi> rois, [int corner = 0]) => PipPlacement.choose(
            frame: frame,
            contentRect: Offset.zero & frame,
            rois: rois,
            preferredCorner: corner,
          );
      const bottomRight = Roi(shape: RoiShape.rect, points: [RoiPoint(0.7, 0.6), RoiPoint(0.95, 0.95)]);
      expect(choose(const []).right, greaterThan(300));
      expect(choose(const [bottomRight]).left, PipPlacement.MARGIN);
      for (final corner in PipPlacement.cornersOf(frame)) {
        expect(corner.left > 180 && corner.top < 50, isFalse);
      }
    });
  });

  test('녹화 상태는 정해진 순서로만 바뀐다', () {
    expect(RecordPhase.idle.canMoveTo(RecordPhase.preparing), isTrue);
    expect(RecordPhase.idle.canMoveTo(RecordPhase.recording), isFalse);
    expect(RecordPhase.preparing.canMoveTo(RecordPhase.error), isTrue);
    expect(RecordPhase.recording.canMoveTo(RecordPhase.idle), isFalse);
    expect(RecordPhase.recording.canMoveTo(RecordPhase.saving), isTrue);
    expect(RecordPhase.recording.canMoveTo(RecordPhase.paused), isTrue);
    expect(RecordPhase.paused.canMoveTo(RecordPhase.recording), isTrue);
    expect(RecordPhase.paused.canMoveTo(RecordPhase.saving), isTrue);
    expect(RecordPhase.paused.canMoveTo(RecordPhase.idle), isFalse);
    expect(RecordPhase.done.canMoveTo(RecordPhase.preparing), isTrue);
  });

  test('녹화 중 원본 조작을 답변 시각에 맞춰 되풀이한다', () {
    const events = [
      SyncEvent(timeMs: 0, positionMs: 15000, isPlaying: true, rate: 1, roiCount: 0),
      SyncEvent(timeMs: 4000, positionMs: 19000, isPlaying: false, rate: 1, roiCount: 1),
      SyncEvent(timeMs: 6000, positionMs: 30000, isPlaying: true, rate: 2, roiCount: 1),
    ];
    int at(int ms) => SyncEvent.sourcePositionAt(events, ms, fallbackMs: 0);
    expect([at(0), at(2000), at(5000), at(7000)], [15000, 17000, 19000, 32000]);
    expect(SyncEvent.sourcePositionAt(const [], 500, fallbackMs: 1234), 1234);
    expect(SyncEvent.activeAt(events, 5000)!.roiCount, 1);
  });

  test('가로로 50dp를 넘고 세로의 1.5배를 넘게 밀었을 때만 파일을 넘긴다', () {
    expect(SwipeArea.stepOf(const Offset(-60, 10)), 1);
    expect(SwipeArea.stepOf(const Offset(60, 10)), -1);
    expect(SwipeArea.stepOf(const Offset(-50, 0)), 0);
    expect(SwipeArea.stepOf(const Offset(-60, 45)), 0);
  });
}
