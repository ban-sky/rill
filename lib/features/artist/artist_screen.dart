import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/core/utils/format.dart';
import 'package:rill/data/models/album.dart';
import 'package:rill/data/models/artist.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/features/library/album_screen.dart';
import 'package:rill/state/library_controller.dart';
import 'package:rill/state/player_controller.dart';

class ArtistScreen extends StatelessWidget {
  const ArtistScreen({super.key, required this.artistId});

  final String artistId;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryController>();
    final player = context.watch<PlayerController>();
    final colors = context.rill;
    final artist = library.artistById(artistId);

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        title: const Text('艺人'),
        leading: const BackButton(),
      ),
      body: artist == null
          ? const EmptyState(
              icon: Icons.person_outline_rounded,
              title: '没有找到这位艺人',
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
                        _ArtistHeader(
                          artist: artist,
                          onPlay: () => player.playQueue(artist.tracks),
                          onShuffle: () {
                            final tracks = [...artist.tracks]..shuffle(Random());
                            player.playQueue(tracks);
                          },
                        ),
                        if (artist.albums.isNotEmpty) ...[
                          const SizedBox(height: 34),
                          SectionHeader(
                            title: '专辑',
                            subtitle: '${artist.albumCount} 张',
                          ),
                          _AlbumWrap(albums: artist.albums),
                        ],
                        const SizedBox(height: 30),
                        SectionHeader(
                          title: '歌曲',
                          subtitle: '${artist.songCount} 首',
                        ),
                        Divider(height: 1, color: colors.line),
                        const SizedBox(height: 4),
                        for (var index = 0;
                            index < artist.tracks.length;
                            index++)
                          SongRow(
                            track: artist.tracks[index],
                            showCover: false,
                            showAlbum: true,
                            starred: library.isStarred(artist.tracks[index].id),
                            onToggleStar: () =>
                                library.toggleStar(artist.tracks[index].id),
                            onPlay: () => player.playQueue(
                              artist.tracks,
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

class _ArtistHeader extends StatelessWidget {
  const _ArtistHeader({
    required this.artist,
    required this.onPlay,
    required this.onShuffle,
  });

  final Artist artist;
  final VoidCallback onPlay;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final cover = CoverArt(
      filePath: artist.coverPath,
      url: artist.coverUrl,
      size: context.isCompactLayout ? 124 : 160,
      radius: 999,
      icon: Icons.person_rounded,
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          artist.displayName,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: context.isCompactLayout ? 25 : 32,
              ),
        ),
        const SizedBox(height: 7),
        Text(
          '${artist.albumCount} 张专辑 · ${artist.songCount} 首歌曲 · '
          '${formatTotalDuration(artist.tracks.fold(
            Duration.zero,
            (sum, track) => sum + track.duration,
          ))}',
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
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
          const SizedBox(height: 20),
          info,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        cover,
        const SizedBox(width: 26),
        Expanded(child: info),
      ],
    );
  }
}

class _AlbumWrap extends StatelessWidget {
  const _AlbumWrap({required this.albums});

  final List<Album> albums;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 860
            ? 5
            : width >= 640
                ? 4
                : 2;
        final itemWidth = (width - (columns - 1) * 14) / columns;
        return Wrap(
          spacing: 14,
          runSpacing: 20,
          children: [
            for (final album in albums)
              SizedBox(
                width: itemWidth,
                child: AlbumCard(
                  album: album,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => AlbumScreen(albumId: album.id),
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
