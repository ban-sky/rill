import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../core/utils/format.dart';
import '../../data/models/track.dart';
import '../../state/player_controller.dart';
import '../../state/remote_library_controller.dart';
import '../common/widgets.dart';
import '../playlists/add_to_playlist.dart';

class TrackListScreen extends StatelessWidget {
  const TrackListScreen({
    super.key,
    required this.title,
    required this.tracks,
    this.subtitle,
    this.coverUrl,
  });

  final String title;
  final String? subtitle;
  final String? coverUrl;
  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final remote = context.watch<RemoteLibraryController>();
    final player = context.read<PlayerController>();
    final total = tracks.fold<Duration>(Duration.zero, (sum, item) => sum + item.duration);
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: Text(title)),
      body: tracks.isEmpty
          ? const EmptyState(
              icon: Icons.queue_music_rounded,
              title: '暂无歌曲',
              description: '稍后刷新试试。',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CoverArt(
                              url: coverUrl,
                              artist: tracks.isEmpty ? null : tracks.first.displayArtist,
                              album: tracks.isEmpty ? null : tracks.first.displayAlbum,
                              title: title,
                              size: 92,
                              radius: 16,
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${tracks.length} 首 · ${formatTotalDuration(total)}',
                                    style: TextStyle(fontSize: 12.5, color: colors.muted),
                                  ),
                                  if (subtitle != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitle!,
                                      style: TextStyle(fontSize: 12, color: colors.muted),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            FilledButton.icon(
                              onPressed: () => player.playQueue(tracks),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('播放全部'),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: () {
                                final copy = [...tracks]..shuffle();
                                player.playQueue(copy);
                              },
                              icon: const Icon(Icons.shuffle_rounded),
                              label: const Text('随机播放'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        for (var i = 0; i < tracks.length; i++)
                          SongRow(
                            track: tracks[i],
                            leading: SizedBox(
                              width: 26,
                              child: Text(
                                '${i + 1}',
                                textAlign: TextAlign.right,
                                style: TextStyle(fontSize: 12.5, color: colors.muted),
                              ),
                            ),
                            onPlay: () => player.playQueue(tracks, index: i),
                            starred: remote.isStarred(tracks[i]),
                            onToggleStar: () async {
                              try {
                                await remote.toggleStar(tracks[i]);
                              } catch (error) {
                                if (context.mounted) showRillSnack(context, '操作失败：$error');
                              }
                            },
                            onAddToPlaylist: () => showAddToPlaylistSheet(context, tracks[i]),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
