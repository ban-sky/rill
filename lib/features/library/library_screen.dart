import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/data/remote/remote_media.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/features/library/album_screen.dart';
import 'package:rill/features/library/artist_screen.dart';
import 'package:rill/features/library/favorites_screen.dart';
import 'package:rill/features/playlists/add_to_playlist.dart';
import 'package:rill/state/player_controller.dart';
import 'package:rill/state/remote_library_controller.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final remote = context.read<RemoteLibraryController>();
      if (remote.songs.isEmpty) remote.ensureSongs();
      if (!remote.loading) remote.refresh();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _openFavorites() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const FavoritesScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final remote = context.watch<RemoteLibraryController>();
    final colors = context.rill;
    final compact = context.isCompactLayout;
    final songs = remote.songs;

    return Column(
      children: [
        PageHeader(
          title: '资料库',
          subtitle: remote.active == null
              ? '连接服务器后浏览音乐'
              : '${remote.active!.name} · ${remote.albums.length} 张专辑',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: '我喜欢的',
                onPressed: _openFavorites,
                icon: const Icon(Icons.favorite_border_rounded),
              ),
              IconButton(
                tooltip: '刷新',
                onPressed: remote.loading ? null : () => remote.refresh(),
                icon: remote.loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 24),
          child: TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            tabs: const [
              Tab(text: '歌曲'),
              Tab(text: '专辑'),
              Tab(text: '艺人'),
            ],
          ),
        ),
        if (remote.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: colors.danger),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    remote.error!,
                    style: TextStyle(fontSize: 12, color: colors.danger),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _SongsTab(
                songs: songs,
                loading: remote.songsLoading,
                onRefresh: () => remote.ensureSongs(force: true),
              ),
              _AlbumsTab(albums: remote.albums),
              _ArtistsTab(artists: remote.artists),
            ],
          ),
        ),
      ],
    );
  }
}

class _SongsTab extends StatelessWidget {
  const _SongsTab({
    required this.songs,
    required this.loading,
    required this.onRefresh,
  });

  final List<Track> songs;
  final bool loading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    if (loading && songs.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (songs.isEmpty) {
      return EmptyState(
        icon: Icons.music_note_rounded,
        title: '还没有歌曲',
        description: '服务器曲库可能是空的，或仍在加载。',
        action: OutlinedButton(
          onPressed: onRefresh,
          child: const Text('重新加载'),
        ),
      );
    }
    final remote = context.watch<RemoteLibraryController>();
    final player = context.read<PlayerController>();
    final colors = context.rill;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: Row(
            children: [
              FilledButton.icon(
                onPressed: () => player.playQueue(songs),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('播放全部'),
              ),
              const SizedBox(width: 9),
              OutlinedButton(
                onPressed: () {
                  final shuffled = List.of(songs)..shuffle(Random());
                  player.playQueue(shuffled);
                },
                child: const Icon(Icons.shuffle_rounded, size: 18),
              ),
              const Spacer(),
              Text(
                '${songs.length} 首',
                style: TextStyle(color: colors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 100),
            itemCount: songs.length,
            itemBuilder: (context, index) {
              final track = songs[index];
              return SongRow(
                track: track,
                starred: remote.isStarred(track),
                onToggleStar: () async {
                  try {
                    await remote.toggleStar(track);
                  } catch (error) {
                    if (context.mounted) {
                      showRillSnack(context, '操作失败：$error');
                    }
                  }
                },
                onAddToPlaylist: () => showAddToPlaylistSheet(context, track),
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
  const _AlbumsTab({required this.albums});

  final List<RemoteAlbum> albums;

  @override
  Widget build(BuildContext context) {
    if (albums.isEmpty) {
      return const EmptyState(
        icon: Icons.album_outlined,
        title: '还没有专辑',
        description: '连接服务器并刷新后，专辑会显示在这里。',
      );
    }
    final remote = context.watch<RemoteLibraryController>();
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: context.isCompactLayout ? 170 : 210,
        mainAxisExtent: context.isCompactLayout ? 225 : 260,
        crossAxisSpacing: 16,
        mainAxisSpacing: 18,
      ),
      itemCount: albums.length,
      itemBuilder: (context, index) {
        final album = albums[index];
        return AlbumCard(
          album: album,
          starred: remote.isAlbumStarred(album),
          onToggleStar: () async {
            try {
              await remote.toggleAlbumStar(album);
            } catch (error) {
              if (context.mounted) {
                showRillSnack(context, '操作失败：$error');
              }
            }
          },
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AlbumScreen(albumId: album.id, initial: album),
            ),
          ),
        );
      },
    );
  }
}

class _ArtistsTab extends StatelessWidget {
  const _ArtistsTab({required this.artists});

  final List<RemoteArtist> artists;

  @override
  Widget build(BuildContext context) {
    if (artists.isEmpty) {
      return const EmptyState(
        icon: Icons.person_outline_rounded,
        title: '还没有艺人',
        description: '服务器返回艺人列表后会显示在这里。',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      itemCount: artists.length,
      itemBuilder: (context, index) {
        final artist = artists[index];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          leading: CoverArt(
            url: artist.coverUrl,
            size: 48,
            radius: 999,
            icon: Icons.person_rounded,
          ),
          title: Text(
            artist.name,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          subtitle: Text('${artist.albumCount} 张专辑'),
          trailing: const Icon(Icons.chevron_right_rounded, size: 19),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ArtistScreen(
                artistId: artist.id,
                initial: artist,
              ),
            ),
          ),
        );
      },
    );
  }
}
