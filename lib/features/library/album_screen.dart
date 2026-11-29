import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/core/utils/format.dart';
import 'package:rill/data/models/album.dart';
import 'package:rill/features/artist/artist_screen.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/state/library_controller.dart';
import 'package:rill/state/player_controller.dart';

class AlbumScreen extends StatelessWidget {
  const AlbumScreen({super.key, required this.albumId});

  final String albumId;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryController>();
    final player = context.watch<PlayerController>();
    final colors = context.rill;
    final album = library.albumById(albumId);

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        title: const Text('专辑'),
        leading: const BackButton(),
      ),
      body: album == null
          ? const EmptyState(
              icon: Icons.album_outlined,
              title: '这张专辑已经不在了',
              description: '重新扫描音乐库后再试试。',
            )
          : Scrollbar(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  context.isCompactLayout ? 20 : 40,
                  8,
                  context.isCompactLayout ? 20 : 40,
                  40,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _AlbumHeader(
                          album: album,
                          onPlay: () => player.playQueue(album.tracks),
                          onShuffle: () {
                            final tracks = [...album.tracks]..shuffle(Random());
                            player.playQueue(tracks);
                          },
                          onArtist: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ArtistScreen(
                                  artistId: album.artistId,
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 28),
                        Row(
                          children: [
                            Text(
                              '歌曲',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${album.songCount} 首 · '
                              '${formatTotalDuration(album.duration)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Divider(height: 1, color: colors.line),
                        const SizedBox(height: 4),
                        for (var index = 0; index < album.tracks.length; index++)
                          SongRow(
                            track: album.tracks[index],
                            showCover: false,
                            showAlbum: false,
                            leading: Text(
                              '${index + 1}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: colors.muted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            starred: library.isStarred(album.tracks[index].id),
                            onToggleStar: () =>
                                library.toggleStar(album.tracks[index].id),
                            onPlay: () => player.playQueue(
                              album.tracks,
                              index: index,
                            ),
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

class _AlbumHeader extends StatelessWidget {
  const _AlbumHeader({
    required this.album,
    required this.onPlay,
    required this.onShuffle,
    required this.onArtist,
  });

  final Album album;
  final VoidCallback onPlay;
  final VoidCallback onShuffle;
  final VoidCallback onArtist;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final cover = CoverArt(
      filePath: album.coverPath,
      url: album.coverUrl,
      size: context.isCompactLayout ? 150 : 200,
      radius: 18,
      icon: Icons.album_rounded,
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          album.displayTitle,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: context.isCompactLayout ? 24 : 30,
              ),
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: onArtist,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              album.displayArtist,
              style: TextStyle(
                fontSize: 13.5,
                color: colors.accent,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          [
            if (album.year != null) '${album.year} 年',
            '${album.songCount} 首歌曲',
            formatTotalDuration(album.duration),
          ].join(' · '),
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: onPlay,
              icon: const Icon(Icons.play_arrow_rounded, size: 19),
              label: const Text('播放全部'),
            ),
            OutlinedButton.icon(
              onPressed: onShuffle,
              icon: const Icon(Icons.shuffle_rounded, size: 17),
              label: const Text('随机播放'),
            ),
          ],
        ),
      ],
    );

    if (context.isCompactLayout) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: cover),
          const SizedBox(height: 22),
          info,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        cover,
        const SizedBox(width: 28),
        Expanded(child: info),
      ],
    );
  }
}
