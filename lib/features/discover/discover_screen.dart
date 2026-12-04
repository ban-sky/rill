import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../core/utils/format.dart';
import '../../data/models/track.dart';
import '../../data/remote/remote_media.dart';
import '../../data/services/play_history_service.dart';
import '../../features/common/widgets.dart';
import '../../features/library/album_screen.dart';
import '../../features/library/artist_screen.dart';
import '../../features/library/track_list_screen.dart';
import '../../features/playlists/add_to_playlist.dart';
import '../../features/playlists/playlist_screen.dart';
import '../../state/player_controller.dart';
import '../../state/remote_library_controller.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final remote = context.read<RemoteLibraryController>();
      if (remote.songs.isEmpty) unawaited(remote.ensureSongs());
      if (remote.albums.isEmpty) unawaited(remote.refresh());
    });
  }

  List<Track> _dailyPicks(RemoteLibraryController remote) {
    final pool = remote.songs.isNotEmpty ? remote.songs : remote.recentSongs;
    if (pool.isEmpty) return const [];
    final day = DateTime.now().difference(DateTime(2024)).inDays;
    final shuffled = [...pool]..shuffle(Random(day));
    return shuffled.take(50).toList();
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
        builder: (_) => PlaylistScreen(playlistId: playlist.id, initial: playlist),
      ),
    );
  }

  void _openDaily(List<Track> tracks) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TrackListScreen(
          title: '每日推荐',
          subtitle: '50 首单曲',
          tracks: tracks,
          coverUrl: tracks.isEmpty ? null : tracks.first.coverUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final remote = context.watch<RemoteLibraryController>();
    final history = context.watch<PlayHistoryService>();
    final compact = context.isCompactLayout;
    final albums = remote.albums;
    final daily = _dailyPicks(remote);
    final recent = remote.recentSongs;
    final recentlyPlayed = history.recent.take(6).toList();

    if (remote.loading && albums.isEmpty && daily.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return Scrollbar(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(compact ? 20 : 42, compact ? 22 : 34, compact ? 20 : 42, 120),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1380),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '发现',
                        style: Theme.of(context).textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.8,
                            ),
                      ),
                    ),
                    _ServerChip(name: remote.active?.name),
                  ],
                ),
                const SizedBox(height: 24),
                if (daily.isEmpty)
                  _EmptyDaily(onRefresh: () => remote.refresh(includeSongs: true))
                else
                  _DailyHero(
                    tracks: daily,
                    onPlay: () => context.read<PlayerController>().playQueue(daily),
                    onOpen: () => _openDaily(daily),
                  ),
                const SizedBox(height: 30),
                SectionHeader(
                  title: '每日推荐',
                  subtitle: '${daily.length} 首单曲',
                  action: daily.isEmpty
                      ? null
                      : TextButton(onPressed: () => _openDaily(daily), child: const Text('查看全部')),
                ),
                for (var i = 0; i < daily.take(7).length; i++)
                  SongRow(
                    track: daily[i],
                    onPlay: () => context.read<PlayerController>().playQueue(daily, index: i),
                    starred: remote.isStarred(daily[i]),
                    onToggleStar: () => _toggleStar(remote, daily[i]),
                    onAddToPlaylist: () => showAddToPlaylistSheet(context, daily[i]),
                  ),
                if (albums.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  SectionHeader(
                    title: '最近添加 · 专辑',
                    subtitle: '${albums.length} 张',
                    action: TextButton(onPressed: remote.refresh, child: const Text('刷新')),
                  ),
                  SizedBox(
                    height: 252,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: remote.recentAlbums.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 16),
                      itemBuilder: (context, index) {
                        final album = remote.recentAlbums[index];
                        return SizedBox(
                          width: compact ? 156 : 188,
                          child: AlbumCard(
                            album: album,
                            onTap: () => _openAlbum(album),
                            starred: remote.isAlbumStarred(album),
                            onToggleStar: () => _toggleAlbumStar(remote, album),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                if (remote.playlists.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  SectionHeader(title: '歌单', subtitle: '${remote.playlists.length} 个'),
                  SizedBox(
                    height: 238,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: remote.playlists.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 16),
                      itemBuilder: (context, index) {
                        final playlist = remote.playlists[index];
                        return SizedBox(
                          width: compact ? 156 : 188,
                          child: PlaylistCard(
                            playlist: playlist,
                            onTap: () => _openPlaylist(playlist),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                if (recentlyPlayed.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  SectionHeader(title: '最近播放', subtitle: '${recentlyPlayed.length} 首'),
                  for (var i = 0; i < recentlyPlayed.length; i++)
                    SongRow(
                      track: recentlyPlayed[i],
                      onPlay: () => context
                          .read<PlayerController>()
                          .playQueue(recentlyPlayed, index: i),
                      starred: remote.isStarred(recentlyPlayed[i]),
                      onToggleStar: () => _toggleStar(remote, recentlyPlayed[i]),
                      onAddToPlaylist: () =>
                          showAddToPlaylistSheet(context, recentlyPlayed[i]),
                    ),
                ],
                if (recent.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  SectionHeader(title: '最近添加 · 歌曲', subtitle: '${recent.length} 首'),
                  for (var i = 0; i < recent.take(8).length; i++)
                    SongRow(
                      track: recent[i],
                      onPlay: () =>
                          context.read<PlayerController>().playQueue(recent, index: i),
                      starred: remote.isStarred(recent[i]),
                      onToggleStar: () => _toggleStar(remote, recent[i]),
                      onAddToPlaylist: () => showAddToPlaylistSheet(context, recent[i]),
                    ),
                ],
                if (remote.artists.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  SectionHeader(title: '艺人', subtitle: '${remote.artists.length} 位'),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final artist in remote.artists.take(20))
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
                ],
                if (recent.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  _DurationLine(songs: recent),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleStar(RemoteLibraryController remote, Track track) async {
    try {
      await remote.toggleStar(track);
    } catch (error) {
      if (mounted) showRillSnack(context, '操作失败：$error');
    }
  }

  Future<void> _toggleAlbumStar(RemoteLibraryController remote, RemoteAlbum album) async {
    try {
      await remote.toggleAlbumStar(album);
    } catch (error) {
      if (mounted) showRillSnack(context, '操作失败：$error');
    }
  }
}

class _ServerChip extends StatelessWidget {
  const _ServerChip({this.name});
  final String? name;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.dns_outlined, size: 15, color: colors.muted),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 170),
            child: Text(
              name ?? '未连接',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: colors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyHero extends StatelessWidget {
  const _DailyHero({required this.tracks, required this.onPlay, required this.onOpen});

  final List<Track> tracks;
  final VoidCallback onPlay;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final compact = context.isCompactLayout;
    final cover = tracks.isEmpty ? null : tracks.first.coverUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: SizedBox(
        height: compact ? 280 : 360,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover != null)
              Image.network(
                cover,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => ColoredBox(color: colors.accentSoft),
              )
            else
              ColoredBox(color: colors.accentSoft),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x11000000), Color(0xE6111316)],
                  stops: [0, 0.78],
                ),
              ),
            ),
            Positioned(
              left: 26,
              right: 26,
              bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '每日推荐',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 12,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    '${tracks.length} 首单曲',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 28 : 38,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '根据曲库每日更新',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.66),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: onPlay,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF14161A),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('播放全部'),
                      ),
                      const SizedBox(width: 12),
                      TextButton(
                        onPressed: onOpen,
                        style: TextButton.styleFrom(foregroundColor: Colors.white),
                        child: const Text('查看全部'),
                      ),
                    ],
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

class _EmptyDaily extends StatelessWidget {
  const _EmptyDaily({required this.onRefresh});
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 230,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.rill.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: context.rill.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('还没有歌曲', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: onRefresh, child: const Text('刷新')),
        ],
      ),
    );
  }
}

class _DurationLine extends StatelessWidget {
  const _DurationLine({required this.songs});
  final List<Track> songs;

  @override
  Widget build(BuildContext context) {
    final total = songs.fold<Duration>(Duration.zero, (sum, item) => sum + item.duration);
    return Text(
      '${songs.length} 首 · ${formatTotalDuration(total)}',
      style: TextStyle(color: context.rill.muted, fontSize: 12),
    );
  }
}
