import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/data/remote/remote_media.dart';
import 'package:rill/data/remote/remote_server.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/features/servers/remote_album_screen.dart';
import 'package:rill/state/player_controller.dart';
import 'package:rill/state/remote_library_controller.dart';

class ServersScreen extends StatefulWidget {
  const ServersScreen({super.key});

  @override
  State<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends State<ServersScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _searching = false;
  RemoteSearchResult? _result;
  String? _searchError;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String raw) async {
    final query = raw.trim();
    if (query.isEmpty) {
      setState(() {
        _query = '';
        _result = null;
        _searchError = null;
      });
      return;
    }
    setState(() {
      _query = query;
      _searching = true;
      _searchError = null;
    });
    try {
      final result = await context.read<RemoteLibraryController>().search(query);
      if (!mounted) return;
      setState(() => _result = result);
    } catch (error) {
      if (!mounted) return;
      setState(() => _searchError = error.toString());
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _query = '';
      _result = null;
      _searchError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<RemoteLibraryController>();
    final colors = context.rill;
    final compact = context.isCompactLayout;
    final padding = compact ? 20.0 : 36.0;

    return Scrollbar(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(padding, compact ? 22 : 34, padding, 40),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Header(onAdd: _showAddDialog),
                const SizedBox(height: 24),
                if (!controller.hasServers)
                  _EmptyServers(onAdd: _showAddDialog)
                else ...[
                  _ActiveServerCard(controller: controller, onAdd: _showAddDialog),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _runSearch,
                    decoration: InputDecoration(
                      hintText: '搜索服务器上的歌曲或专辑',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: '清除',
                              icon: const Icon(Icons.close_rounded, size: 19),
                              onPressed: _clearSearch,
                            ),
                    ),
                  ),
                  if (_searchError != null) ...[
                    const SizedBox(height: 12),
                    _ErrorLine(message: _searchError!),
                  ],
                  const SizedBox(height: 26),
                  if (_query.isNotEmpty)
                    _SearchResults(
                      query: _query,
                      searching: _searching,
                      result: _result,
                    )
                  else ...[
                    SectionHeader(
                      title: '最新专辑',
                      subtitle: controller.active == null
                          ? null
                          : '${controller.active!.label} · ${controller.albums.length} 张',
                      action: IconButton(
                        tooltip: '刷新',
                        onPressed: controller.loading ? null : controller.refresh,
                        icon: controller.loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded, size: 20),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (controller.error != null)
                      _ErrorLine(message: controller.error!, onRetry: controller.refresh)
                    else if (controller.loading && controller.albums.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 80),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (controller.albums.isEmpty)
                      EmptyState(
                        icon: Icons.album_outlined,
                        title: '服务器上还没有专辑',
                        description: '在 Navidrome 中扫描音乐后，这里就会出现。',
                        action: OutlinedButton.icon(
                          onPressed: controller.refresh,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('重新加载'),
                        ),
                      )
                    else
                      _RemoteAlbumGrid(albums: controller.albums),
                  ],
                ],
                const SizedBox(height: 24),
                Text(
                  '支持 Navidrome、Airsonic、Gonic 等兼容 Subsonic API 的服务器。'
                  '地址填写服务器主页即可，例如 http://192.168.1.10:4533。',
                  style: TextStyle(color: colors.muted, fontSize: 12, height: 1.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddDialog() async {
    final name = TextEditingController();
    final url = TextEditingController(text: 'http://');
    final user = TextEditingController();
    final password = TextEditingController();
    var busy = false;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> connect() async {
              if (url.text.trim().isEmpty || user.text.trim().isEmpty) {
                setDialogState(() => error = '请填写服务器地址和用户名');
                return;
              }
              setDialogState(() {
                busy = true;
                error = null;
              });
              try {
                await context.read<RemoteLibraryController>().addServer(
                      RemoteServer.create(
                        name: name.text,
                        baseUrl: url.text,
                        username: user.text,
                        password: password.text,
                      ),
                    );
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                if (!mounted) return;
                showRillSnack(context, '已连接媒体服务器');
              } catch (err) {
                if (!dialogContext.mounted) return;
                setDialogState(() => error = err.toString());
              } finally {
                if (dialogContext.mounted) setDialogState(() => busy = false);
              }
            }

            return AlertDialog(
              title: const Text('连接媒体服务器'),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '使用 Subsonic API 连接 Navidrome 或其他兼容服务器。密码只保存在本机。',
                        style: TextStyle(fontSize: 13, height: 1.6),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: name,
                        decoration: const InputDecoration(
                          labelText: '名称（可选）',
                          hintText: '家里的音乐库',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: url,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: '服务器地址',
                          hintText: 'http://192.168.1.10:4533',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: user,
                        decoration: const InputDecoration(labelText: '用户名'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: password,
                        obscureText: true,
                        onSubmitted: (_) => busy ? null : connect(),
                        decoration: const InputDecoration(labelText: '密码'),
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(dialogContext).colorScheme.error,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: busy ? null : connect,
                  child: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('连接'),
                ),
              ],
            );
          },
        );
      },
    );
    name.dispose();
    url.dispose();
    user.dispose();
    password.dispose();
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '媒体服务器',
                style: TextStyle(
                  color: colors.ink,
                  fontSize: context.isCompactLayout ? 28 : 34,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '把 Navidrome 上的音乐带到这里',
                style: TextStyle(color: colors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
        FilledButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('连接服务器'),
        ),
      ],
    );
  }
}

class _EmptyServers extends StatelessWidget {
  const _EmptyServers({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 56),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(Icons.dns_rounded, color: colors.accent, size: 30),
          ),
          const SizedBox(height: 20),
          Text(
            '还没有连接服务器',
            style: TextStyle(
              color: colors.ink,
              fontSize: 19,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 420,
            child: Text(
              '溪音可以连接 Navidrome、Airsonic、Gonic 等支持 Subsonic API 的音乐服务器。'
              '填好地址和账号，就能直接播放服务器上的曲库。',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.muted, fontSize: 13, height: 1.7),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.link_rounded, size: 18),
            label: const Text('连接第一个服务器'),
          ),
        ],
      ),
    );
  }
}

class _ActiveServerCard extends StatelessWidget {
  const _ActiveServerCard({required this.controller, required this.onAdd});

  final RemoteLibraryController controller;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final active = controller.active;
    if (active == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.dns_rounded, color: colors.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  active.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  active.baseUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.muted, fontSize: 11.5),
                ),
              ],
            ),
          ),
          if (controller.servers.length > 1)
            PopupMenuButton<String>(
              tooltip: '切换服务器',
              onSelected: controller.selectServer,
              itemBuilder: (context) => [
                for (final server in controller.servers)
                  PopupMenuItem(
                    value: server.id,
                    child: Row(
                      children: [
                        if (server.id == active.id)
                          const Padding(
                            padding: EdgeInsets.only(right: 8),
                            child: Icon(Icons.check_rounded, size: 16),
                          ),
                        Expanded(child: Text(server.label)),
                      ],
                    ),
                  ),
              ],
              icon: const Icon(Icons.swap_horiz_rounded, size: 20),
            ),
          PopupMenuButton<String>(
            tooltip: '服务器设置',
            onSelected: (value) async {
              if (value == 'remove') {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('移除服务器？'),
                    content: Text('将从溪音中移除「${active.label}」，不会影响服务器上的音乐。'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('取消'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('移除'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await controller.removeServer(active.id);
                }
              } else if (value == 'add') {
                onAdd();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'add', child: Text('连接另一台服务器')),
              PopupMenuItem(value: 'remove', child: Text('移除这台服务器')),
            ],
            icon: const Icon(Icons.more_horiz_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({
    required this.query,
    required this.searching,
    required this.result,
  });

  final String query;
  final bool searching;
  final RemoteSearchResult? result;

  @override
  Widget build(BuildContext context) {
    if (searching) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 72),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final data = result;
    if (data == null) return const SizedBox.shrink();
    if (data.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: '没有找到「$query」',
        description: '试试歌曲名、专辑名或艺人的一部分。',
      );
    }
    final colors = context.rill;
    final player = context.read<PlayerController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (data.songs.isNotEmpty) ...[
          SectionHeader(title: '歌曲', subtitle: '${data.songs.length} 首'),
          const SizedBox(height: 8),
          for (var index = 0; index < data.songs.length; index++)
            SongRow(
              track: data.songs[index],
              onPlay: () => player.playQueue(data.songs, index: index),
            ),
          const SizedBox(height: 24),
        ],
        if (data.albums.isNotEmpty) ...[
          SectionHeader(title: '专辑', subtitle: '${data.albums.length} 张'),
          const SizedBox(height: 14),
          _RemoteAlbumGrid(albums: data.albums),
        ],
        const SizedBox(height: 10),
        Text(
          '搜索结果来自 ${context.watch<RemoteLibraryController>().active?.label ?? '媒体服务器'}',
          style: TextStyle(color: colors.muted, fontSize: 11.5),
        ),
      ],
    );
  }
}

class _RemoteAlbumGrid extends StatelessWidget {
  const _RemoteAlbumGrid({required this.albums});

  final List<RemoteAlbum> albums;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 980
            ? 5
            : constraints.maxWidth > 760
                ? 4
                : constraints.maxWidth > 520
                    ? 3
                    : 2;
        const spacing = 16.0;
        final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: albums.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: spacing,
            mainAxisSpacing: 20,
            mainAxisExtent: width + 58,
          ),
          itemBuilder: (context, index) {
            final album = albums[index];
            return _RemoteAlbumCard(album: album);
          },
        );
      },
    );
  }
}

class _RemoteAlbumCard extends StatelessWidget {
  const _RemoteAlbumCard({required this.album});

  final RemoteAlbum album;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RemoteAlbumScreen(albumId: album.id, title: album.name),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: CoverArt(url: album.coverUrl, radius: 16),
          ),
          const SizedBox(height: 10),
          Text(
            album.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.ink,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            album.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, color: colors.danger, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: colors.muted, fontSize: 12, height: 1.5),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text('重试'),
            ),
        ],
      ),
    );
  }
}
