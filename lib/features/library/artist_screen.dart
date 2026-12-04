import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/data/remote/remote_media.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/features/library/album_screen.dart';
import 'package:rill/state/player_controller.dart';
import 'package:rill/state/remote_library_controller.dart';

class ArtistScreen extends StatefulWidget {
  const ArtistScreen({
    super.key,
    required this.artistId,
    this.initial,
  });

  final String artistId;
  final RemoteArtist? initial;

  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  late Future<RemoteArtistDetail> _future;
  List<Track> _songs = const [];
  bool _songsLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = context.read<RemoteLibraryController>().loadArtist(widget.artistId);
    _future.then((detail) {
      if (!mounted) return;
      _loadSongs(detail.artist.name);
    });
  }

  Future<void> _loadSongs(String artistName) async {
    setState(() => _songsLoading = true);
    try {
      final result =
          await context.read<RemoteLibraryController>().search(artistName);
      if (!mounted) return;
      setState(() {
        _songs = result.songs
            .where((track) =>
                track.displayArtist.toLowerCase() == artistName.toLowerCase())
            .take(12)
            .toList();
      });
    } catch (_) {
      // Albums remain useful even when the optional song search fails.
    } finally {
      if (mounted) setState(() => _songsLoading = false);
    }
  }

  void _retry() => setState(_load);

  Future<List<Track>> _allSongs() async {
    final remote = context.read<RemoteLibraryController>();
    final detail = await _future;
    final songs = <Track>[];
    for (final album in detail.albums.take(18)) {
      try {
        songs.addAll((await remote.loadAlbum(album.id)).songs);
      } catch (_) {
        // Skip albums that the server refuses to expand.
      }
    }
    return songs;
  }

  Future<void> _playAll(bool shuffle) async {
    final player = context.read<PlayerController>();
    try {
      final songs = await _allSongs();
      if (songs.isEmpty) {
        if (mounted) showRillSnack(context, '没有找到可播放的歌曲');
        return;
      }
      if (shuffle) songs.shuffle(Random());
      player.playQueue(songs);
    } catch (error) {
      if (mounted) showRillSnack(context, '播放失败：$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Scaffold(
      backgroundColor: colors.canvas,
      body: FutureBuilder<RemoteArtistDetail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return SafeArea(
              child: Center(
                child: EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: '无法加载这位艺人',
                  description: snapshot.error?.toString() ?? '请检查服务器连接。',
                  action: OutlinedButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('重试'),
                  ),
                ),
              ),
            );
          }
          return _ArtistBody(
            detail: snapshot.data!,
            songs: _songs,
            songsLoading: _songsLoading,
            onPlayAll: () => _playAll(false),
            onShuffle: () => _playAll(true),
          );
        },
      ),
    );
  }
}

class _ArtistBody extends StatelessWidget {
  const _ArtistBody({
    required this.detail,
    required this.songs,
    required this.songsLoading,
    required this.onPlayAll,
    required this.onShuffle,
  });

  final RemoteArtistDetail detail;
  final List<Track> songs;
  final bool songsLoading;
  final VoidCallback onPlayAll;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final remote = context.watch<RemoteLibraryController>();
    final player = context.read<PlayerController>();
    final artist = detail.artist;
    final albums = detail.albums;
    final totalSongs =
        albums.fold<int>(0, (value, album) => value + album.songCount);
    final compact = context.isCompactLayout;

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: compact ? 310 : 360,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.accentSoft.withValues(alpha: 0.8),
                  colors.canvas,
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          child: Scrollbar(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                compact ? 20 : 36,
                8,
                compact ? 20 : 36,
                48,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: '返回',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                          const Spacer(),
                          if (remote.active != null)
                            Text(
                              remote.active!.name,
                              style: TextStyle(
                                color: colors.muted,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: Column(
                          children: [
                            CoverArt(
                              url: artist.coverUrl,
                              artist: artist.name,
                              artistImage: true,
                              size: compact ? 126 : 154,
                              radius: 999,
                              icon: Icons.person_rounded,
                            ),
                            const SizedBox(height: 18),
                            Text(
                              artist.name,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: compact ? 28 : 40,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.8,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              '${albums.length} 张专辑 · $totalSongs 首歌曲',
                              style: TextStyle(
                                color: colors.muted,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 10,
                              alignment: WrapAlignment.center,
                              children: [
                                OutlinedButton(
                                  onPressed: onShuffle,
                                  child: const Icon(Icons.shuffle_rounded, size: 18),
                                ),
                                FilledButton.icon(
                                  onPressed: onPlayAll,
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text('播放全部'),
                                ),
                                IconButton.outlined(
                                  tooltip: remote.isArtistStarred(artist)
                                      ? '取消收藏'
                                      : '收藏艺人',
                                  onPressed: () async {
                                    try {
                                      await remote.toggleArtistStar(artist);
                                      if (context.mounted) {
                                        showRillSnack(
                                          context,
                                          remote.isArtistStarred(artist)
                                              ? '已收藏 ${artist.name}'
                                              : '已取消收藏',
                                        );
                                      }
                                    } catch (error) {
                                      if (context.mounted) {
                                        showRillSnack(context, '操作失败：$error');
                                      }
                                    }
                                  },
                                  icon: Icon(
                                    remote.isArtistStarred(artist)
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    size: 19,
                                    color: remote.isArtistStarred(artist)
                                        ? colors.danger
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                      SectionHeader(
                        title: '专辑',
                        subtitle: '${albums.length} 张',
                      ),
                      if (albums.isEmpty)
                        Text(
                          '服务器没有返回专辑。',
                          style: TextStyle(color: colors.muted),
                        )
                      else
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: compact ? 170 : 200,
                            mainAxisExtent: compact ? 220 : 250,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 18,
                          ),
                          itemCount: albums.length,
                          itemBuilder: (context, index) {
                            final album = albums[index];
                            return AlbumCard(
                              album: album,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => AlbumScreen(
                                    albumId: album.id,
                                    initial: album,
                                  ),
                                ),
                              ),
                              starred: remote.isAlbumStarred(album),
                              onToggleStar: () async {
                                try {
                                  await remote.toggleAlbumStar(album);
                                } catch (error) {
                                  if (context.mounted) {
                                    showRillSnack(
                                      context,
                                      '操作失败：$error',
                                    );
                                  }
                                }
                              },
                            );
                          },
                        ),
                      const SizedBox(height: 30),
                      SectionHeader(
                        title: '歌曲',
                        subtitle: songsLoading ? '正在获取…' : '热门歌曲',
                      ),
                      if (songsLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (songs.isEmpty)
                        Text(
                          '没有找到这位艺人的歌曲。',
                          style: TextStyle(color: colors.muted),
                        )
                      else
                        for (var index = 0; index < songs.length; index++)
                          SongRow(
                            track: songs[index],
                            starred: remote.isStarred(songs[index]),
                            onToggleStar: () async {
                              try {
                                await remote.toggleStar(songs[index]);
                              } catch (error) {
                                if (context.mounted) {
                                  showRillSnack(context, '操作失败：$error');
                                }
                              }
                            },
                            onPlay: () =>
                                player.playQueue(songs, index: index),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
