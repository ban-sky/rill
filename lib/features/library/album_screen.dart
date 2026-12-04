import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/core/utils/format.dart';
import 'package:rill/data/remote/remote_media.dart';
import 'package:rill/data/services/download_service.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/features/library/artist_screen.dart';
import 'package:rill/features/playlists/add_to_playlist.dart';
import 'package:rill/state/player_controller.dart';
import 'package:rill/state/remote_library_controller.dart';

class AlbumScreen extends StatefulWidget {
  const AlbumScreen({
    super.key,
    required this.albumId,
    this.initial,
  });

  final String albumId;
  final RemoteAlbum? initial;

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends State<AlbumScreen> {
  late Future<RemoteAlbumDetail> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = context.read<RemoteLibraryController>().loadAlbum(widget.albumId);
  }

  void _retry() {
    setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        title: const Text('专辑'),
      ),
      body: FutureBuilder<RemoteAlbumDetail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: EmptyState(
                icon: Icons.cloud_off_rounded,
                title: '无法加载这张专辑',
                description: snapshot.error?.toString() ?? '请检查服务器连接。',
                action: OutlinedButton.icon(
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('重试'),
                ),
              ),
            );
          }
          return _AlbumBody(
            detail: snapshot.data!,
            fallback: widget.initial,
          );
        },
      ),
    );
  }
}

class _AlbumBody extends StatelessWidget {
  const _AlbumBody({required this.detail, this.fallback});

  final RemoteAlbumDetail detail;
  final RemoteAlbum? fallback;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final remote = context.watch<RemoteLibraryController>();
    final player = context.read<PlayerController>();
    final album = detail.album;
    final songs = detail.songs;
    final total = Duration(
      seconds: album.durationSeconds ??
          songs.fold<int>(0, (value, track) => value + track.duration.inSeconds),
    );
    final compact = context.isCompactLayout;
    final starred = remote.isAlbumStarred(album);

    Future<void> toggleAlbum() async {
      try {
        await remote.toggleAlbumStar(album);
      } catch (error) {
        if (context.mounted) showRillSnack(context, '操作失败：$error');
      }
    }

    return Scrollbar(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(compact ? 20 : 36, 8, compact ? 20 : 36, 48),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (compact)
                  Column(
                    children: [
                      Hero(
                        tag: 'album-${album.id}',
                        child: CoverArt(
                          url: album.coverUrl ?? fallback?.coverUrl,
                          artist: album.artist,
                          album: album.name,
                          size: 220,
                          radius: 22,
                        ),
                      ),
                      const SizedBox(height: 22),
                      _AlbumInfo(
                        album: album,
                        total: total,
                        songCount: songs.length,
                        starred: starred,
                        onStar: toggleAlbum,
                        onPlay: songs.isEmpty
                            ? null
                            : () => player.playQueue(songs),
                        onShuffle: songs.isEmpty
                            ? null
                            : () {
                                final shuffled = List.of(songs)..shuffle(Random());
                                player.playQueue(shuffled);
                              },
                      ),
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Hero(
                        tag: 'album-${album.id}',
                        child: CoverArt(
                          url: album.coverUrl ?? fallback?.coverUrl,
                          artist: album.artist,
                          album: album.name,
                          size: 220,
                          radius: 22,
                        ),
                      ),
                      const SizedBox(width: 30),
                      Expanded(
                        child: _AlbumInfo(
                          album: album,
                          total: total,
                          songCount: songs.length,
                          starred: starred,
                          onStar: toggleAlbum,
                          onPlay: songs.isEmpty
                              ? null
                              : () => player.playQueue(songs),
                          onShuffle: songs.isEmpty
                              ? null
                              : () {
                                  final shuffled = List.of(songs)..shuffle(Random());
                                  player.playQueue(shuffled);
                                },
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 28),
                Divider(color: colors.line, height: 1),
                const SizedBox(height: 10),
                if (songs.isEmpty)
                  const EmptyState(
                    icon: Icons.music_off_rounded,
                    title: '这张专辑没有可播放的歌曲',
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
                    child: Row(
                      children: [
                        Text('歌曲', style: TextStyle(color: colors.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () async {
                            try {
                              await context.read<DownloadService>().downloadAll(songs);
                              if (context.mounted) showRillSnack(context, '已加入下载');
                            } catch (error) {
                              if (context.mounted) showRillSnack(context, '$error');
                            }
                          },
                          icon: const Icon(Icons.download_rounded, size: 17),
                          label: const Text('下载全部'),
                        ),
                      ],
                    ),
                  ),
                if (songs.isNotEmpty)
                  for (var index = 0; index < songs.length; index++)
                    SongRow(
                      track: songs[index],
                      showAlbum: false,
                      leading: SizedBox(
                        width: 26,
                        child: Text(
                          '${index + 1}'.padLeft(2, '0'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.muted, fontSize: 12),
                        ),
                      ),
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
                      onPlay: () => player.playQueue(songs, index: index),
                    ),
                const SizedBox(height: 20),
                Text(
                  '来自 ${album.artist} · ${album.songCount} 首',
                  style: TextStyle(color: colors.muted, fontSize: 11.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AlbumInfo extends StatelessWidget {
  const _AlbumInfo({
    required this.album,
    required this.total,
    required this.songCount,
    required this.starred,
    required this.onStar,
    required this.onPlay,
    required this.onShuffle,
  });

  final RemoteAlbum album;
  final Duration total;
  final int songCount;
  final bool starred;
  final VoidCallback onStar;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final compact = context.isCompactLayout;
    return Column(
      crossAxisAlignment:
          compact ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          album.name,
          textAlign: compact ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            color: colors.ink,
            fontSize: compact ? 26 : 38,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            height: 1.18,
          ),
        ),
        const SizedBox(height: 9),
        InkWell(
          onTap: album.artistId == null
              ? null
              : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ArtistScreen(artistId: album.artistId!),
                    ),
                  ),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              album.artist,
              style: TextStyle(
                color: colors.muted,
                fontSize: 14.5,
                decoration: album.artistId == null
                    ? TextDecoration.none
                    : TextDecoration.underline,
                decorationColor: colors.muted,
              ),
            ),
          ),
        ),
        const SizedBox(height: 13),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: compact ? WrapAlignment.center : WrapAlignment.start,
          children: [
            if (album.year != null) _Meta(text: '${album.year}'),
            _Meta(text: '$songCount 首'),
            if (total.inSeconds > 0) _Meta(text: formatTotalDuration(total)),
          ],
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: compact ? WrapAlignment.center : WrapAlignment.start,
          children: [
            FilledButton.icon(
              onPressed: onPlay,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('播放全部'),
            ),
            OutlinedButton.icon(
              onPressed: onShuffle,
              icon: const Icon(Icons.shuffle_rounded, size: 18),
              label: const Text('随机播放'),
            ),
            IconButton.outlined(
              tooltip: starred ? '取消收藏专辑' : '收藏专辑',
              onPressed: onStar,
              icon: Icon(
                starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 19,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.line),
      ),
      child: Text(text, style: TextStyle(fontSize: 11.5, color: colors.muted)),
    );
  }
}
