import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../core/utils/format.dart';
import '../../data/services/download_service.dart';
import '../../state/player_controller.dart';
import '../common/widgets.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final downloads = context.watch<DownloadService>();
    final entries = downloads.entries;
    final tracks = entries.map((entry) => entry.toTrack()).toList();

    return Column(
      children: [
        PageHeader(
          title: '歌曲下载',
          subtitle: '${entries.length} 首 · ${formatBytes(downloads.usageBytes)}',
          trailing: IconButton(
            tooltip: '清空',
            onPressed: entries.isEmpty
                ? null
                : () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('清空下载'),
                        content: const Text('删除全部已下载的歌曲？'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('取消'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('清空'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) await downloads.clear();
                  },
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? const EmptyState(
                  icon: Icons.download_rounded,
                  title: '还没有下载歌曲',
                  
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: colors.line.withValues(alpha: 0.6),
                  ),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      leading: CoverArt(
                        url: entry.coverUrl,
                        artist: entry.artist,
                        album: entry.album,
                        title: entry.title,
                        size: 50,
                        radius: 10,
                      ),
                      title: Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${entry.artist} · ${formatBytes(entry.bytes)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: colors.muted),
                      ),
                      onTap: () => context.read<PlayerController>().playQueue(tracks, index: index),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: '播放',
                            onPressed: () => context.read<PlayerController>().playQueue(tracks, index: index),
                            icon: const Icon(Icons.play_arrow_rounded),
                          ),
                          IconButton(
                            tooltip: '删除',
                            onPressed: () => downloads.remove(entry.trackId),
                            icon: const Icon(Icons.close_rounded, size: 19),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
