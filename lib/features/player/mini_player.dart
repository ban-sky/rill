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

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Material(
          color: colors.surface,
          child: InkWell(
            onTap: () => openPlayer(context),
            child: Container(
              height: 62,
              decoration: BoxDecoration(
                border: Border.all(color: colors.line),
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
                      child: Row(
                        children: [
                          CoverArt(
                            url: track.coverUrl,
                            artist: track.displayArtist,
                            album: track.displayAlbum,
                            title: track.title,
                            size: 42,
                            radius: 10,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  track.displayArtist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: colors.muted),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: player.playing ? '暂停' : '播放',
                            onPressed: player.togglePlay,
                            icon: Icon(
                              player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              size: 26,
                              color: colors.ink,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: '下一首',
                            onPressed: player.next,
                            icon: Icon(Icons.skip_next_rounded, size: 23, color: colors.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                  LinearProgressIndicator(
                    value: player.progress,
                    minHeight: 2,
                    backgroundColor: colors.surfaceAlt,
                    valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
