import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../core/utils/format.dart';
import '../../state/player_controller.dart';
import '../../state/remote_library_controller.dart';
import '../common/widgets.dart';
import '../playlists/add_to_playlist.dart';
import 'player_screen.dart';

class DesktopPlayerBar extends StatelessWidget {
  const DesktopPlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final player = context.watch<PlayerController>();
    final track = player.current;
    return Container(
      height: 86,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: track == null
          ? Row(
              children: [
                Icon(Icons.graphic_eq_rounded, size: 20, color: colors.muted),
                const SizedBox(width: 10),
                Text('选择一首歌开始播放', style: TextStyle(color: colors.muted, fontSize: 13)),
                const Spacer(),
                Text('溪音 Rill Beta', style: TextStyle(color: colors.muted, fontSize: 11)),
              ],
            )
          : Row(
              children: [
                SizedBox(
                  width: 252,
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => openPlayer(context, lyrics: true),
                        child: CoverArt(
                          url: track.coverUrl,
                          artist: track.displayArtist,
                          album: track.displayAlbum,
                          title: track.title,
                          size: 52,
                          radius: 10,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: colors.ink, fontSize: 14.5, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: colors.muted, fontSize: 12)),
                          ],
                        ),
                      ),
                      _HeartButton(track: track),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _BarButton(
                            icon: player.shuffle ? Icons.shuffle_rounded : Icons.shuffle_outlined,
                            active: player.shuffle,
                            onTap: player.toggleShuffle,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          _BarButton(icon: Icons.skip_previous_rounded, onTap: player.previous, size: 25),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 34,
                            height: 34,
                            child: FilledButton(
                              onPressed: player.togglePlay,
                              style: FilledButton.styleFrom(
                                padding: EdgeInsets.zero,
                                shape: const CircleBorder(),
                                backgroundColor: colors.accent,
                                foregroundColor: colors.onAccent,
                              ),
                              child: Icon(player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 21),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _BarButton(icon: Icons.skip_next_rounded, onTap: player.next, size: 25),
                          const SizedBox(width: 6),
                          _BarButton(
                            icon: player.repeat.name == 'off' ? Icons.repeat_rounded : Icons.repeat_one_rounded,
                            active: player.repeat.name != 'off',
                            onTap: player.cycleRepeat,
                            size: 18,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          SizedBox(
                            width: 36,
                            child: Text(formatDuration(player.position),
                                textAlign: TextAlign.right,
                                style: TextStyle(color: colors.muted, fontSize: 9.5)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: player.progress,
                                minHeight: 3,
                                backgroundColor: colors.surfaceAlt,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 36,
                            child: Text(formatDuration(player.duration),
                                style: TextStyle(color: colors.muted, fontSize: 9.5)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 200,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (MediaQuery.sizeOf(context).width >= 1150) ...[
                        _BarButton(
                          icon: player.volume == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                          onTap: player.toggleMute,
                          size: 19,
                        ),
                        SizedBox(
                          width: 82,
                          child: Slider(
                            value: player.volume.clamp(0.0, 1.0),
                            onChanged: player.setVolume,
                          ),
                        ),
                      ],
                      _BarButton(icon: Icons.queue_music_rounded, onTap: () => showQueueSheet(context), size: 20),
                      PopupMenuButton<String>(
                        tooltip: '更多',
                        icon: Icon(Icons.more_horiz_rounded, size: 20, color: colors.muted),
                        onSelected: (value) {
                          if (value == 'playlist') showAddToPlaylistSheet(context, track);
                          if (value == 'player') openPlayer(context);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'playlist', child: Text('添加到歌单')),
                          PopupMenuItem(value: 'player', child: Text('打开播放页')),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _HeartButton extends StatelessWidget {
  const _HeartButton({required this.track});
  final dynamic track;

  @override
  Widget build(BuildContext context) {
    final remote = context.watch<RemoteLibraryController>();
    final colors = context.rill;
    final starred = remote.isStarred(track);
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: starred ? '取消收藏' : '收藏',
      onPressed: () => remote.toggleStar(track),
      icon: Icon(
        starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        size: 18,
        color: starred ? colors.danger : colors.muted,
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({required this.icon, required this.onTap, this.active = false, this.size = 20});

  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return SizedBox(
      width: 30,
      height: 30,
      child: IconButton(
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        tooltip: '',
        onPressed: onTap,
        icon: Icon(icon, size: size, color: active ? colors.accent : colors.muted),
      ),
    );
  }
}
