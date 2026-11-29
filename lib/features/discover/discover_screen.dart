import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/core/utils/format.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/data/remote/remote_media.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/features/library/album_screen.dart';
import 'package:rill/features/library/artist_screen.dart';
import 'package:rill/features/library/favorites_screen.dart';
import 'package:rill/features/playlists/add_to_playlist.dart';
import 'package:rill/features/playlists/playlist_screen.dart';
import 'package:rill/state/player_controller.dart';
import 'package:rill/state/remote_library_controller.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  bool _playingHero = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final remote = context.read<RemoteLibraryController>();
      if (remote.songs.isEmpty) unawaited(remote.ensureSongs());
    });
  }

  Future<void> _playAlbum(RemoteAlbum album) async {
    if (_playingHero) return;
    setState(() => _playingHero = true);
    try {
      final detail =
          await context.read<RemoteLibraryController>().loadAlbum(album.id);
      if (!mounted) return;
      if (detail.songs.isEmpty) {
        showRillSnack(context, '这张专辑没有可播放的歌曲');
        return;
      }
      context.read<PlayerController>().playQueue(detail.songs);
    } catch (error) {
      if (mounted) showRillSnack(context, '播放失败：$error');
    } finally {
      if (mounted) setState(() => _playingHero = false);
    }
  }

  void _openAlbum(RemoteAlbum album) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AlbumScreen(albumId: album.id, initial: album),
      ),
    );
  }

  void _openPlaylist(RemotePlaylist playlist) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaylistScreen(
          playlistId: playlist.id,
          initial: playlist,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final remote = context.watch<RemoteLibraryController>();
    final colors = context.rill;
    final compact = context.isCompactLayout;
    final albums = remote.albums;
    final songs = remote.recentSongs;
    final playlists = remote.playlists;

    if (remote.loading && albums.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (albums.isEmpty) {
      return Column(
        children: [
          PageHeader(
            title: '发现',
            subtitle: remote.active == null ? '还没有连接服务器' : '曲库还是空的',
          ),
          Expanded(
            child: EmptyState(
              icon: Icons.cloud_off_rounded,
              title: '暂时没有内容',
              description: remote.error ?? '刷新服务器，或检查媒体库是否有音乐。',
              action: OutlinedButton.icon(
                onPressed: () => remote.refresh(includeSongs: true),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('刷新'),
              ),
            ),
          ),
        ],
      );
    }

    final hero = albums[DateTime.now().day % albums.length];
    return Scrollbar(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          compact ? 20 : 32,
          compact ? 22 : 30,
          compact ? 20 : 32,
          110,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1160),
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
                            _greeting(),
                            style: TextStyle(
                              color: colors.muted,
                              fontSize: 13,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '发现',
                            style: Theme.of(context)
                                .textTheme
                                .displaySmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.7,
                                ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: colors.line),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.dns_outlined, size: 14, color: colors.muted),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: Text(
                              remote.active?.name ?? '未连接',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: colors.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _HeroCard(
                  album: hero,
                  busy: _playingHero,
                  onPlay: () => _playAlbum(hero),
                  onOpen: () => _openAlbum(hero),
                ),
                const SizedBox(height: 30),
                SectionHeader(
                  title: '最近添加 · 专辑',
                  subtitle: '${albums.length} 张',
                  action: TextButton(
                    onPressed: () => remote.refresh(),
                    child: const Text('刷新'),
                  ),
                ),
                SizedBox(
                  height: 224,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: remote.recentAlbums.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      final album = remote.recentAlbums[index];
                      return SizedBox(
                        width: compact ? 150 : 170,
                        child: AlbumCard(
                          album: album,
                          onTap: () => _openAlbum(album),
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
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 28),
                if (playlists.isNotEmpty) ...[
                  SectionHeader(
                    title: '歌单',
                    subtitle: '${playlists.length} 个',
                  ),
                  SizedBox(
                    height: 218,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: playlists.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (context, index) {
                        final playlist = playlists[index];
                        return SizedBox(
                          width: compact ? 150 : 170,
                          child: PlaylistCard(
                            playlist: playlist,
                            onTap: () => _openPlaylist(playlist),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
                Row(
                  children: [
                    Expanded(
                      child: SectionHeader(
                        title: '最近添加 · 歌曲',
                        subtitle: '${songs.length} 首',
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const FavoritesScreen(),
                        ),
                      ),
                      child: const Text('我喜欢的'),
                    ),
                  ],
                ),
                if (songs.isEmpty)
                  Text(
                    '歌曲仍在加载，稍后再看看。',
                    style: TextStyle(color: colors.muted, fontSize: 13),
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
                      onAddToPlaylist: () =>
                          showAddToPlaylistSheet(context, songs[index]),
                      onPlay: () => context
                          .read<PlayerController>()
                          .playQueue(songs, index: index),
                    ),
                const SizedBox(height: 22),
                SectionHeader(
                  title: '艺人',
                  subtitle: '${remote.artists.length} 位',
                ),
                Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: [
                    for (final artist in remote.artists.take(18))
                      ArtistChip(
                        artist: artist,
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
                if (songs.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  _DurationLine(songs: songs),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 6) return '夜深了，听点安静的音乐';
    if (hour < 12) return '早上好，今天想听什么';
    if (hour < 18) return '下午好，给耳朵放个假';
    return '晚上好，让音乐陪你一会儿';
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.album,
    required this.busy,
    required this.onPlay,
    required this.onOpen,
  });

  final RemoteAlbum album;
  final bool busy;
  final VoidCallback onPlay;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final compact = context.isCompactLayout;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: compact ? 300 : 340,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (album.coverUrl != null)
              Image.network(album.coverUrl!, fit: BoxFit.cover)
            else
              ColoredBox(color: colors.accentSoft),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x22000000), Color(0xDD0B0C0B)],
                  stops: [0, 0.78],
                ),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: Material(
                color: const Color(0x66000000),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: IconButton(
                  tooltip: '播放',
                  onPressed: busy ? null : onPlay,
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.play_arrow_rounded, size: 26),
                ),
              ),
            ),
            Positioned(
              left: 22,
              right: 22,
              bottom: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '每日推荐',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 11.5,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 26 : 34,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    album.year == null
                        ? album.artist
                        : '${album.artist} · ${album.year}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: onOpen,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                    label: const Text('查看专辑'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DurationLine extends StatelessWidget {
  const _DurationLine({required this.songs});

  final List<Track> songs;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final total = songs.fold<Duration>(
      Duration.zero,
      (value, track) => value + track.duration,
    );
    return Text(
      '曲库中的 ${songs.length} 首最近歌曲 · ${formatTotalDuration(total)}',
      style: TextStyle(color: colors.muted, fontSize: 11.5),
    );
  }
}
