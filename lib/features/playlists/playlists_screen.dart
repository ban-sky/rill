import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../data/remote/remote_media.dart';
import '../../state/remote_library_controller.dart';
import '../common/widgets.dart';
import 'add_to_playlist.dart';
import 'playlist_screen.dart';

class PlaylistsScreen extends StatefulWidget {
  const PlaylistsScreen({super.key});

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  bool _busy = false;

  Future<void> _refresh() async {
    setState(() => _busy = true);
    try {
      await context.read<RemoteLibraryController>().loadPlaylists();
    } catch (error) {
      if (mounted) showRillSnack(context, '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final name = await promptPlaylistName(context, title: '新建歌单');
    if (name == null || !mounted) return;
    try {
      await context.read<RemoteLibraryController>().createPlaylist(name);
      await _refresh();
      if (mounted) showRillSnack(context, '已创建「$name」');
    } catch (error) {
      if (mounted) showRillSnack(context, '$error');
    }
  }

  Future<void> _rename(RemotePlaylist playlist) async {
    final name = await promptPlaylistName(
      context,
      title: '重命名歌单',
      initial: playlist.name,
    );
    if (name == null || !mounted) return;
    try {
      await context.read<RemoteLibraryController>().renamePlaylist(playlist, name);
      await _refresh();
    } catch (error) {
      if (mounted) showRillSnack(context, '$error');
    }
  }

  Future<void> _delete(RemotePlaylist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除歌单'),
        content: Text('确定删除「${playlist.name}」？歌曲本身不会被删除。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('删除')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<RemoteLibraryController>().deletePlaylist(playlist);
      await _refresh();
    } catch (error) {
      if (mounted) showRillSnack(context, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final remote = context.watch<RemoteLibraryController>();
    final playlists = remote.playlists;
    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          color: colors.accent,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
                sliver: SliverToBoxAdapter(
                  child: PageHeader(
                    title: '歌单',
                    subtitle: remote.active == null ? '尚未连接媒体服务器' : '来自 ${remote.active!.name}',
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: _busy ? null : _refresh,
                          icon: _busy
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.refresh_rounded),
                          tooltip: '刷新',
                        ),
                        const SizedBox(width: 4),
                        FilledButton.icon(
                          onPressed: _create,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('新建'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (remote.loading && playlists.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (playlists.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.queue_music_rounded,
                    title: '还没有歌单',
                    description: '音乐服务器上的歌单会显示在这里，也可以现在新建一个。',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 140),
                  sliver: SliverLayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.crossAxisExtent;
                      final columns = width > 980
                          ? 4
                          : width > 680
                              ? 3
                              : 2;
                      return SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          mainAxisSpacing: 18,
                          crossAxisSpacing: 18,
                          childAspectRatio: 0.78,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => _PlaylistTile(
                            playlist: playlists[index],
                            onOpen: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PlaylistScreen(
                                  playlistId: playlists[index].id,
                                  initial: playlists[index],
                                ),
                              ),
                            ),
                            onRename: () => _rename(playlists[index]),
                            onDelete: () => _delete(playlists[index]),
                          ),
                          childCount: playlists.length,
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistTile extends StatelessWidget {
  const _PlaylistTile({
    required this.playlist,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
  });

  final RemotePlaylist playlist;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onOpen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: PlaylistCard(playlist: playlist, onTap: onOpen)),
                const SizedBox(height: 10),
                Text(
                  playlist.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.ink, fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  '${playlist.songCount} 首歌曲',
                  style: TextStyle(color: colors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: Material(
            color: colors.canvas.withValues(alpha: 0.72),
            shape: const CircleBorder(),
            child: PopupMenuButton<String>(
              tooltip: '歌单操作',
              icon: Icon(Icons.more_horiz_rounded, size: 18, color: colors.ink),
              onSelected: (value) {
                if (value == 'rename') onRename();
                if (value == 'delete') onDelete();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'rename', child: Text('重命名')),
                PopupMenuItem(value: 'delete', child: Text('删除歌单')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
