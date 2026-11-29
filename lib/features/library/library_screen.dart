import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/data/models/album.dart';
import 'package:rill/data/models/artist.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/features/artist/artist_screen.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/features/library/album_screen.dart';
import 'package:rill/state/library_controller.dart';
import 'package:rill/state/player_controller.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryController>();
    final colors = context.rill;
    final query = _query.trim().toLowerCase();

    final songs = query.isEmpty
        ? library.songs
        : library.songs
            .where((track) =>
                track.title.toLowerCase().contains(query) ||
                track.artist.toLowerCase().contains(query) ||
                track.album.toLowerCase().contains(query) ||
                track.genre.toLowerCase().contains(query))
            .toList(growable: false);
    final albums = query.isEmpty
        ? library.albums
        : library.albums
            .where((album) =>
                album.displayTitle.toLowerCase().contains(query) ||
                album.displayArtist.toLowerCase().contains(query))
            .toList(growable: false);
    final artists = query.isEmpty
        ? library.artists
        : library.artists
            .where((artist) => artist.displayName.toLowerCase().contains(query))
            .toList(growable: false);

    return DefaultTabController(
      length: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              context.isCompactLayout ? 20 : 36,
              context.isCompactLayout ? 22 : 32,
              context.isCompactLayout ? 20 : 36,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '曲库',
                            style: Theme.of(context)
                                .textTheme
                                .headlineLarge
                                ?.copyWith(
                                  fontSize:
                                      context.isCompactLayout ? 28 : 34,
                                ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${library.tracks.length} 首歌曲 · '
                            '${library.albums.length} 张专辑 · '
                            '${library.artists.length} 位艺人',
                            style: TextStyle(fontSize: 12.5, color: colors.muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '扫描音乐库',
                      onPressed: library.isScanning ? null : library.scan,
                      icon: library.isScanning
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 21),
                    ),
                    IconButton(
                      tooltip: '管理音乐文件夹',
                      onPressed: widget.onOpenSettings,
                      icon: const Icon(Icons.create_new_folder_outlined, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: '搜索歌曲、专辑或艺人',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清空',
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 14),
                const TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  dividerHeight: 0,
                  tabs: [
                    Tab(text: '歌曲'),
                    Tab(text: '专辑'),
                    Tab(text: '艺人'),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.line),
          Expanded(
            child: TabBarView(
              children: [
                _SongsTab(
                  songs: songs,
                  query: _query,
                  onOpenSettings: widget.onOpenSettings,
                  scanning: library.isScanning,
                ),
                _AlbumsTab(albums: albums, query: _query),
                _ArtistsTab(artists: artists, query: _query),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SongsTab extends StatelessWidget {
  const _SongsTab({
    required this.songs,
    required this.query,
    required this.onOpenSettings,
    required this.scanning,
  });

  final List<Track> songs;
  final String query;
  final VoidCallback onOpenSettings;
  final bool scanning;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    if (songs.isEmpty) {
      return EmptyState(
        icon: query.isEmpty
            ? Icons.library_music_outlined
            : Icons.search_off_rounded,
        title: query.isEmpty ? '曲库里还没有歌曲' : '没有找到“$query”',
        description: query.isEmpty
            ? '添加一个音乐文件夹，然后扫描本地文件。'
            : '换一个关键词，或者检查搜索内容。',
        action: query.isEmpty
            ? OutlinedButton.icon(
                onPressed: onOpenSettings,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('添加音乐文件夹'),
              )
            : null,
      );
    }
    final library = context.watch<LibraryController>();
    final player = context.watch<PlayerController>();

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            context.isCompactLayout ? 18 : 30,
            12,
            context.isCompactLayout ? 14 : 26,
            8,
          ),
          child: Row(
            children: [
              Text(
                '${songs.length} 首',
                style: TextStyle(fontSize: 12.5, color: colors.muted),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  final shuffled = [...songs]..shuffle(Random());
                  player.playQueue(shuffled);
                },
                icon: const Icon(Icons.shuffle_rounded, size: 16),
                label: const Text('随机'),
              ),
              const SizedBox(width: 4),
              FilledButton.icon(
                onPressed: () => player.playQueue(songs),
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('播放全部'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.fromLTRB(
              context.isCompactLayout ? 10 : 22,
              0,
              context.isCompactLayout ? 10 : 22,
              24,
            ),
            itemCount: songs.length,
            itemBuilder: (context, index) {
              final track = songs[index];
              return SongRow(
                track: track,
                starred: library.isStarred(track.id),
                onToggleStar: () => library.toggleStar(track.id),
                onPlay: () => player.playQueue(songs, index: index),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AlbumsTab extends StatelessWidget {
  const _AlbumsTab({required this.albums, required this.query});

  final List<Album> albums;
  final String query;

  @override
  Widget build(BuildContext context) {
    if (albums.isEmpty) {
      return EmptyState(
        icon: query.isEmpty ? Icons.album_outlined : Icons.search_off_rounded,
        title: query.isEmpty ? '还没有专辑' : '没有找到匹配的专辑',
        description: query.isEmpty ? '扫描音乐库后，专辑会自动整理在这里。' : null,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final padding = context.isCompactLayout ? 18.0 : 30.0;
        final available = width - padding * 2;
        final columns = width >= 1120
            ? 6
            : width >= 900
                ? 5
                : width >= 680
                    ? 4
                    : width >= 440
                        ? 3
                        : 2;
        final itemWidth = (available - (columns - 1) * 14) / columns;
        return GridView.builder(
          padding: EdgeInsets.fromLTRB(padding, 20, padding, 28),
          itemCount: albums.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 14,
            mainAxisSpacing: 20,
            mainAxisExtent: itemWidth + 54,
          ),
          itemBuilder: (context, index) {
            final album = albums[index];
            return AlbumCard(
              album: album,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AlbumScreen(albumId: album.id),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ArtistsTab extends StatelessWidget {
  const _ArtistsTab({required this.artists, required this.query});

  final List<Artist> artists;
  final String query;

  @override
  Widget build(BuildContext context) {
    if (artists.isEmpty) {
      return EmptyState(
        icon: query.isEmpty ? Icons.people_outline_rounded : Icons.search_off_rounded,
        title: query.isEmpty ? '还没有艺人' : '没有找到匹配的艺人',
        description: query.isEmpty ? '歌曲里的艺人标签会汇总在这里。' : null,
      );
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        context.isCompactLayout ? 14 : 26,
        12,
        context.isCompactLayout ? 14 : 26,
        24,
      ),
      itemCount: artists.length,
      itemBuilder: (context, index) {
        final artist = artists[index];
        return _ArtistRow(artist: artist);
      },
    );
  }
}

class _ArtistRow extends StatelessWidget {
  const _ArtistRow({required this.artist});

  final Artist artist;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ArtistScreen(artistId: artist.id),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            CoverArt(
              filePath: artist.coverPath,
              size: 46,
              radius: 999,
              icon: Icons.person_rounded,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    artist.displayName,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${artist.albumCount} 张专辑 · ${artist.songCount} 首歌曲',
                    style: TextStyle(fontSize: 11.8, color: colors.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: colors.muted),
          ],
        ),
      ),
    );
  }
}
