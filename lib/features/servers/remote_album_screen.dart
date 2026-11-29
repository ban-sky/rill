
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/core/utils/format.dart';
import 'package:rill/data/remote/remote_media.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/state/player_controller.dart';
import 'package:rill/state/remote_library_controller.dart';

class RemoteAlbumScreen extends StatefulWidget {
  const RemoteAlbumScreen({super.key, required this.albumId, this.title});

  final String albumId;
  final String? title;

  @override
  State<RemoteAlbumScreen> createState() => _RemoteAlbumScreenState();
}

class _RemoteAlbumScreenState extends State<RemoteAlbumScreen> {
  late Future<RemoteAlbumDetail> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<RemoteLibraryController>().loadAlbum(widget.albumId);
  }

  void _reload() {
    setState(() {
      _future = context.read<RemoteLibraryController>().loadAlbum(widget.albumId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.canvas,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.title?.isNotEmpty == true ? widget.title! : '专辑'),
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
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('重试'),
                ),
              ),
            );
          }
          final detail = snapshot.data!;
          return _AlbumBody(detail: detail);
        },
      ),
    );
  }
}

class _AlbumBody extends StatelessWidget {
  const _AlbumBody({required this.detail});

  final RemoteAlbumDetail detail;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final album = detail.album;
    final player = context.read<PlayerController>();
    final songs = detail.songs;
    final total = Duration(seconds: album.durationSeconds ?? 0);

    return Scrollbar(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          context.isCompactLayout ? 20 : 36,
          12,
          context.isCompactLayout ? 20 : 36,
          48,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (context.isCompactLayout)
                  Center(
                    child: CoverArt(
                      url: album.coverUrl,
                      size: 210,
                      radius: 20,
                    ),
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      CoverArt(url: album.coverUrl, size: 210, radius: 20),
                      const SizedBox(width: 28),
                      Expanded(
                        child: _AlbumInfo(
                          album: album,
                          total: total,
                          songCount: songs.length,
                          playable: songs.isNotEmpty,
                          onPlay: () => player.playQueue(songs),
                          onShuffle: () {
                            final shuffled = List.of(songs)..shuffle(Random());
                            player.playQueue(shuffled);
                          },
                        ),
                      ),
                    ],
                  ),
                if (context.isCompactLayout) ...[
                  const SizedBox(height: 22),
                  _AlbumInfo(
                    album: album,
                    total: total,
                    songCount: songs.length,
                    playable: songs.isNotEmpty,
                    onPlay: () => player.playQueue(songs),
                    onShuffle: () {
                      final shuffled = List.of(songs)..shuffle(Random());
                      player.playQueue(shuffled);
                    },
                  ),
                ],
                const SizedBox(height: 30),
                Divider(color: colors.line, height: 1),
                const SizedBox(height: 12),
                if (songs.isEmpty)
                  const EmptyState(
                    icon: Icons.music_off_rounded,
                    title: '这张专辑没有可播放的歌曲',
                    description: '服务器可能没有返回歌曲列表。',
                  )
                else
                  for (var index = 0; index < songs.length; index++)
                    SongRow(
                      track: songs[index],
                      showAlbum: false,
                      leading: SizedBox(
                        width: 26,
                        child: Text(
                          '${index + 1}'.padLeft(2, '0'),
                          style: TextStyle(
                            color: colors.muted,
                            fontSize: 12,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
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
    required this.playable,
    required this.onPlay,
    required this.onShuffle,
  });

  final RemoteAlbum album;
  final Duration total;
  final int songCount;
  final bool playable;
  final VoidCallback onPlay;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Column(
      crossAxisAlignment:
          context.isCompactLayout ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          album.name,
          textAlign: context.isCompactLayout ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            color: colors.ink,
            fontSize: context.isCompactLayout ? 25 : 34,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.8,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          album.artist,
          style: TextStyle(color: colors.muted, fontSize: 14),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: context.isCompactLayout ? WrapAlignment.center : WrapAlignment.start,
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
          alignment: context.isCompactLayout ? WrapAlignment.center : WrapAlignment.start,
          children: [
            FilledButton.icon(
              onPressed: playable ? onPlay : null,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('播放全部'),
            ),
            OutlinedButton.icon(
              onPressed: playable ? onShuffle : null,
              icon: const Icon(Icons.shuffle_rounded, size: 18),
              label: const Text('随机播放'),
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: TextStyle(color: colors.muted, fontSize: 11)),
    );
  }
}
