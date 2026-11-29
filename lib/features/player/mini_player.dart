import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/features/player/player_screen.dart';
import 'package:rill/state/player_controller.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerController>();
    final track = player.current;
    final colors = context.rill;
    if (track == null) return const SizedBox.shrink();

    return Material(
      color: colors.surface,
      child: InkWell(
        onTap: () => openPlayer(context),
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.line)),
          ),
          child: Column(
            children: [
              LinearProgressIndicator(
                value: player.progress,
                minHeight: 2,
                backgroundColor: colors.line,
                valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
                  child: Row(
                    children: [
                      CoverArt(
                        filePath: track.coverPath,
                        url: track.coverUrl,
                        size: 44,
                        radius: 9,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              track.displayArtist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: player.playing ? '暂停' : '播放',
                        onPressed: player.togglePlay,
                        icon: Icon(
                          player.playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 26,
                        ),
                      ),
                      IconButton(
                        tooltip: '下一首',
                        onPressed: player.next,
                        icon: const Icon(Icons.skip_next_rounded, size: 24),
                      ),
                      if (context.isWideLayout)
                        IconButton(
                          tooltip: '播放队列',
                          onPressed: () => showQueueSheet(context),
                          icon: const Icon(Icons.queue_music_rounded, size: 22),
                        ),
                      const SizedBox(width: 2),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
