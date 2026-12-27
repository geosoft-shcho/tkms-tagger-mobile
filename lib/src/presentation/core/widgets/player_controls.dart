import 'package:fluent_ui/fluent_ui.dart';

import '../format.dart';
import '../media/media_player.dart';
import '../themes/app_theme.dart';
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
