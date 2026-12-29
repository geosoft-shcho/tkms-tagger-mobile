import 'package:fluent_ui/fluent_ui.dart';

import '../format.dart';
import '../media/media_player.dart';
import '../themes/app_theme.dart';
import 'icon_action.dart';
import 'progress_line.dart';

/// 재생기 자리의 상태(재생 중, 위치)가 바뀔 때마다 다시 그린다.
class PlayerBuilder extends StatelessWidget {
  final PlayerSlot slot;
  final Widget Function(BuildContext context, MediaPlayer? player) builder;

  const PlayerBuilder({super.key, required this.slot, required this.builder});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: slot,
        builder: (context, _) {
          final player = slot.player;
          if (player == null) return builder(context, null);
          return ListenableBuilder(listenable: player, builder: (context, _) => builder(context, player));
        },
      );
}

/// 진행 막대와 `00:03 / 01:00`
class PlayerProgress extends StatelessWidget {
  final int positionMs;
  final int durationMs;

  const PlayerProgress({super.key, required this.positionMs, required this.durationMs});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_XS,
        children: [
          ProgressLine(durationMs == 0 ? 0 : positionMs / durationMs),
          Text(
            '${formatTime(positionMs)} / ${formatTime(durationMs)}',
            textAlign: TextAlign.end,
            style: context.timeStyle,
          ),
        ],
      );
}

/// 끌거나 눌러서 위치를 옮기는 재생 막대
class SeekBar extends StatelessWidget {
  static const double _HEAD_WIDTH = 3;
  static const double _HEAD_HEIGHT = 36;

  final int positionMs;
  final int durationMs;
  final ValueChanged<int> onSeek;

  const SeekBar({super.key, required this.positionMs, required this.durationMs, required this.onSeek});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final value = durationMs == 0 ? 0.0 : (positionMs / durationMs).clamp(0, 1).toDouble();
          void seekTo(Offset position) =>
              onSeek((position.dx / constraints.maxWidth * durationMs).round().clamp(0, durationMs));
          return Semantics(
            label: '재생 막대',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => seekTo(details.localPosition),
              onHorizontalDragUpdate: (details) => seekTo(details.localPosition),
              child: SizedBox(
                height: AppSizes.TOUCH,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ProgressLine(value),
                    Align(
                      alignment: Alignment(value * 2 - 1, 0),
                      child: Container(width: _HEAD_WIDTH, height: _HEAD_HEIGHT, color: context.palette.ink),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

/// 재생 버튼, 막대, 시간을 놓은 한 줄. 세 화면의 재생 줄은 모두 이것을 쓴다.
class PlaybackRow extends StatelessWidget {
  /// 글자를 키우면 시간이 두 줄로 나뉘어 막대 자리를 남긴다.
  static const double _TIME_MAX_WIDTH = 160;

  final MediaPlayer? player;

  /// 재생기를 열기 전에 보여줄 길이
  final int durationMs;

  /// 멈춰 있을 때 재생 버튼의 이름
  final String playName;
  final VoidCallback onTapPlay;
  final Widget bar;

  const PlaybackRow({
    super.key,
    required this.player,
    required this.onTapPlay,
    required this.bar,
    this.durationMs = 0,
    this.playName = '재생',
  });

  @override
  Widget build(BuildContext context) {
    final isPlaying = player?.isPlaying ?? false;
    return Row(
      spacing: AppSizes.GAP_S,
      children: [
        IconAction(
          icon: isPlaying ? FluentIcons.pause : FluentIcons.play,
          name: isPlaying ? '정지' : playName,
          onPressed: player == null ? null : onTapPlay,
        ),
        Expanded(child: bar),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _TIME_MAX_WIDTH),
          child: Text(
            '${formatTime(player?.positionMs ?? 0)} / ${formatTime(player?.durationMs ?? durationMs)}',
            textAlign: TextAlign.end,
            style: context.timeStyle,
          ),
        ),
      ],
    );
  }
}
