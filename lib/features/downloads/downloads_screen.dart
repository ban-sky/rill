import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../core/utils/format.dart';
import '../../data/services/stream_cache_service.dart';
import '../../state/player_controller.dart';
import '../common/widgets.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final cache = context.watch<StreamCacheService>();
    final entries = cache.entries;
    final tracks = entries.map((entry) => entry.toTrack()).toList();

    return Column(
      children: [
        PageHeader(
          title: '下载管理',
          subtitle: '${formatBytes(cache.usageBytes)} / ${cache.limitMb} MB',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: '清空',
                onPressed: entries.isEmpty ? null : cache.clear,
                icon: const Icon(Icons.delete_sweep_outlined),
              ),
            ],
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? const EmptyState(
                  icon: Icons.download_done_rounded,
                  title: '还没有缓存',
                  description: '播放过的歌曲会保存在这里。',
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
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                      leading: CoverArt(url: entry.coverUrl, size: 46, radius: 10),
                      title: Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${entry.artist} · ${formatBytes(entry.bytes)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: colors.muted),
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
                            onPressed: () => cache.remove(entry.trackId),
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
