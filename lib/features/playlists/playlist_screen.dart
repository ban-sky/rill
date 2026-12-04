import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../core/utils/format.dart';
import '../../data/models/track.dart';
import '../../data/remote/remote_media.dart';
import '../../data/services/download_service.dart';
import '../../state/player_controller.dart';
import '../../state/remote_library_controller.dart';
import '../common/widgets.dart';
import 'add_to_playlist.dart';

class PlaylistScreen extends StatefulWidget {
  const PlaylistScreen({super.key, required this.playlistId, this.initial});

  final String playlistId;
  final RemotePlaylist? initial;

  @override
  State<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> {
  late Future<RemotePlaylistDetail> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<RemoteLibraryController>().loadPlaylist(widget.playlistId);
  }

  void _reload() {
    setState(() {
      _future = context.read<RemoteLibraryController>().loadPlaylist(widget.playlistId);
    });
  }

  Future<void> _rename(RemotePlaylist playlist) async {
    final name = await promptPlaylistName(context, title: '重命名歌单', initial: playlist.name);
    if (name == null || !mounted) return;
    try {
      await context.read<RemoteLibraryController>().renamePlaylist(playlist, name);
      _reload();
    } catch (error) {
      if (mounted) showRillSnack(context, '$error');
    }
  }

  Future<void> _delete(RemotePlaylist playlist, List<Track> songs) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除歌单'),
        content: Text('确定删除「${playlist.name}」？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('删除')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<RemoteLibraryController>().deletePlaylist(playlist);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showRillSnack(context, '$error');
    }
  }

  Future<void> _removeTrack(RemotePlaylist playlist, int index) async {
    try {
      await context.read<RemoteLibraryController>().removeFromPlaylist(playlist, index);
      _reload();
    } catch (error) {
      if (mounted) showRillSnack(context, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final remote = context.watch<RemoteLibraryController>();
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.canvas,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('歌单'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _reload, tooltip: '刷新'),
          const SizedBox(width: 6),
        ],
      ),
      body: FutureBuilder<RemotePlaylistDetail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return EmptyState(
              icon: Icons.cloud_off_rounded,
              title: '无法读取歌单',
              description: '${snapshot.error}',
              action: FilledButton(onPressed: _reload, child: const Text('重试')),
            );
          }
          final detail = snapshot.data!;
          final playlist = detail.playlist;
          final songs = detail.songs;
          final duration = songs.fold<Duration>(
            Duration.zero,
            (value, track) => value + track.duration,
          );
          final cover = songs.isEmpty ? null : songs.first.coverUrl;
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 10),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: PopupMenuButton<String>(
                          icon: const Icon(Icons.more_horiz_rounded),
                          onSelected: (value) {
                            if (value == 'rename') _rename(playlist);
                            if (value == 'delete') _delete(playlist, songs);
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'rename', child: Text('重命名')),
                            PopupMenuItem(value: 'delete', child: Text('删除歌单')),
                          ],
                        ),
                      ),
                      CoverArt(url: cover, size: 190, radius: 18),
                      const SizedBox(height: 18),
                      Text(
                        playlist.name,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.ink, fontSize: 26, fontWeight: FontWeight.w700),
                      ),
                      if (playlist.comment.trim().isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text(
                          playlist.comment,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.muted, fontSize: 13, height: 1.5),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        '${songs.length} 首歌曲 · ${formatTotalDuration(duration)}',
                        style: TextStyle(color: colors.muted, fontSize: 12),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.outlined(
                            onPressed: songs.isEmpty
                                ? null
                                : () {
                                    final shuffled = [...songs]..shuffle();
                                    context.read<PlayerController>().playQueue(shuffled);
                                  },
                            icon: const Icon(Icons.shuffle_rounded),
                            tooltip: '随机播放',
                          ),
                          const SizedBox(width: 14),
                          FilledButton.icon(
                            onPressed: songs.isEmpty
                                ? null
                                : () => context.read<PlayerController>().playQueue(songs),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 18),
                              child: Text('顺序播放'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.outlined(
                            onPressed: songs.isEmpty
                                ? null
                                : () async {
                                    try {
                                      await context.read<DownloadService>().downloadAll(songs);
                                      if (context.mounted) showRillSnack(context, '已加入下载');
                                    } catch (error) {
                                      if (context.mounted) showRillSnack(context, '$error');
                                    }
                                  },
                            icon: const Icon(Icons.download_rounded),
                            tooltip: '下载全部',
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              if (songs.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.music_note_rounded,
                    title: '歌单还是空的',
                    
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 130),
                  sliver: SliverList.builder(
                    itemCount: songs.length,
                    itemBuilder: (context, index) {
                      final track = songs[index];
                      return SongRow(
                        track: track,
                        leading: SizedBox(
                          width: 26,
                          child: Text(
                            '${index + 1}',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.muted, fontSize: 12),
                          ),
                        ),
                        starred: remote.isStarred(track),
                        onToggleStar: () => _toggleStar(track),
                        onAddToPlaylist: () => showAddToPlaylistSheet(context, track),
                        onRemoveFromPlaylist: () => _removeTrack(playlist, index),
                        onPlay: () => context.read<PlayerController>().playQueue(songs, index: index),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _toggleStar(Track track) async {
    try {
      await context.read<RemoteLibraryController>().toggleStar(track);
    } catch (error) {
      if (mounted) showRillSnack(context, '$error');
    }
  }
}
