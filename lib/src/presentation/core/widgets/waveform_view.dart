import 'package:fluent_ui/fluent_ui.dart';
import 'package:waveform_pro/waveform_pro.dart';

import '../themes/app_theme.dart';

/// 음성 답변의 파형. 녹음 중인 소리와 저장한 답변에 함께 쓴다.
class WaveformView extends StatelessWidget {
  static const double _BAR_PITCH = 5;

  /// 소리 크기(0~1)
  final List<double> levels;

  /// 재생한 비율(0~1). 녹음 중에는 null
  final double? progress;

  const WaveformView({super.key, required this.levels, this.progress});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final samples = progress == null ? _latest((width / _BAR_PITCH).floor()) : levels;
        final pixelsPerSample = progress == null || samples.isEmpty ? _BAR_PITCH : width / samples.length;
        return ColoredBox(
          color: palette.neutralSoft,
          child: CustomPaint(
            size: constraints.biggest,
            painter: WaveformPainter(
              data: WaveformData(samples: samples, durationSeconds: 1),
              style: WaveformStyle(
                waveColor: progress == null ? palette.recording : palette.lineStrong,
                playedWaveColor: palette.primary,
                backgroundColor: palette.neutralSoft,
                renderMode: WaveformRenderMode.bars,
              ),
              pixelsPerSample: pixelsPerSample,
              scrollOffset: 0,
              viewportWidth: width,
              playheadPosition: progress ?? -1,
            ),
          ),
        );
      },
    );
  }

  List<double> _latest(int count) => levels.length <= count ? levels : levels.sublist(levels.length - count);
}
