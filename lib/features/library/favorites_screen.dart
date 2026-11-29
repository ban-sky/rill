import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/features/library/album_screen.dart';
import 'package:rill/features/library/artist_screen.dart';
import 'package:rill/features/playlists/add_to_playlist.dart';
import 'package:rill/state/player_controller.dart';
import 'package:rill/state/remote_library_controller.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remote = context.watch<RemoteLibraryController>();
    final player = context.read<PlayerController>();
    final colors = context.rill;
    final songs = remote.starredSongs;

    return Scaffold(
      appBar: AppBar(
        title: const Text('我喜欢的'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: '歌曲'),
            Tab(text: '专辑'),
            Tab(text: '艺人'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          if (songs.isEmpty)
            const EmptyState(
              icon: Icons.favorite_border_rounded,
              title: '还没有喜欢的歌曲',
              description: '在歌曲旁点一下爱心，它就会出现在这里。',
            )
          else
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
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
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 100),
                    itemCount: songs.length,
                    itemBuilder: (context, index) {
                      final track = songs[index];
                      return SongRow(
                        track: track,
                        starred: true,
                        onToggleStar: () async {
                          try {
                            await remote.toggleStar(track);
                          } catch (error) {
                            if (context.mounted) {
                              showRillSnack(context, '操作失败：$error');
                            }
                          }
                        },
                        onAddToPlaylist: () =>
                            showAddToPlaylistSheet(context, track),
                        onPlay: () => player.playQueue(songs, index: index),
                      );
                    },
                  ),
                ),
              ],
            ),
          if (remote.starredAlbums.isEmpty)
            const EmptyState(
              icon: Icons.album_outlined,
              title: '还没有收藏专辑',
              description: '在专辑页面点爱心收藏。',
            )
          else
            GridView.builder(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 200,
                mainAxisExtent: 250,
                crossAxisSpacing: 16,
                mainAxisSpacing: 18,
              ),
              itemCount: remote.starredAlbums.length,
              itemBuilder: (context, index) {
                final album = remote.starredAlbums[index];
                return AlbumCard(
                  album: album,
                  starred: true,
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
                      builder: (_) =>
                          AlbumScreen(albumId: album.id, initial: album),
                    ),
                  ),
                );
              },
            ),
          if (remote.starredArtists.isEmpty)
            const EmptyState(
              icon: Icons.person_outline_rounded,
              title: '还没有收藏艺人',
              description: '艺人收藏将在后续版本开放。',
            )
          else
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
              children: [
                for (final artist in remote.starredArtists)
                  ListTile(
                    leading: CoverArt(
                      url: artist.coverUrl,
                      size: 46,
                      radius: 999,
                    ),
                    title: Text(artist.name),
                    subtitle: Text('${artist.albumCount} 张专辑'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ArtistScreen(
                          artistId: artist.id,
                          initial: artist,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
