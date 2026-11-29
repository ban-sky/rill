import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/data/remote/remote_media.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/state/remote_library_controller.dart';

Future<String?> promptPlaylistName(
  BuildContext context, {
  String title = '新建歌单',
  String initial = '',
}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        decoration: const InputDecoration(hintText: '给歌单起个名字'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(dialogContext, controller.text.trim()),
          child: const Text('保存'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (result == null || result.isEmpty) return null;
  return result;
}

Future<void> showAddToPlaylistSheet(
  BuildContext context,
  Track track,
) async {
  final remote = context.read<RemoteLibraryController>();
  if (!remote.hasServers) {
    showRillSnack(context, '请先连接一个媒体服务器');
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: context.rill.surface,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '添加到歌单',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: context.rill.muted,
                ),
              ),
              const SizedBox(height: 18),
              if (remote.playlists.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    '服务器上还没有歌单，先新建一个吧。',
                    style: TextStyle(color: context.rill.muted, fontSize: 13),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: remote.playlists.length,
                    itemBuilder: (context, index) {
                      final playlist = remote.playlists[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CoverArt(
                          url: playlist.coverUrl,
                          size: 42,
                          radius: 8,
                          icon: Icons.queue_music_rounded,
                        ),
                        title: Text(playlist.name),
                        subtitle: Text('${playlist.songCount} 首'),
                        onTap: () async {
                          Navigator.pop(sheetContext);
                          try {
                            await remote.addToPlaylist(playlist, track);
                            if (context.mounted) {
                              showRillSnack(context, '已添加到「${playlist.name}」');
                            }
                          } catch (error) {
                            if (context.mounted) {
                              showRillSnack(context, '添加失败：$error');
                            }
                          }
                        },
                      );
                    },
                  ),
                ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final name = await promptPlaylistName(context);
                    if (name == null) return;
                    if (!sheetContext.mounted) return;
                    Navigator.pop(sheetContext);
                    try {
                      await remote.createPlaylist(name, tracks: [track]);
                      if (context.mounted) {
                        showRillSnack(context, '已创建歌单「$name」');
                      }
                    } catch (error) {
                      if (context.mounted) {
                        showRillSnack(context, '创建失败：$error');
                      }
                    }
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('新建歌单并添加'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showPlaylistPickerForPlaylistAction(
  BuildContext context,
  RemotePlaylist playlist,
  Track track,
) async {
  try {
    await context.read<RemoteLibraryController>().addToPlaylist(playlist, track);
    if (context.mounted) showRillSnack(context, '已添加到「${playlist.name}」');
  } catch (error) {
    if (context.mounted) showRillSnack(context, '添加失败：$error');
  }
}
