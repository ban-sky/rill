import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/context_ext.dart';
import '../../core/utils/format.dart';
import '../../data/services/stream_cache_service.dart';
import '../../data/services/update_service.dart';
import '../../state/remote_library_controller.dart';
import '../../state/settings_controller.dart';
import '../common/widgets.dart';
import '../downloads/downloads_screen.dart';
import '../servers/server_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final settings = context.watch<SettingsController>();
    final remote = context.watch<RemoteLibraryController>();
    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 140),
          children: [
            const PageHeader(title: '设置'),
            const SizedBox(height: 22),
            _Section(
              title: '媒体服务器',
              child: remote.active == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('连接 Navidrome、Airsonic 或 Subsonic。', style: TextStyle(color: colors.muted)),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => showAddServerDialog(context),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('连接服务器'),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        _ServerSummary(remote: remote),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(builder: (_) => const ServersScreen()),
                                ),
                                icon: const Icon(Icons.dns_outlined, size: 18),
                                label: const Text('管理服务器'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            IconButton.outlined(
                              onPressed: () => showAddServerDialog(context),
                              icon: const Icon(Icons.add_rounded),
                              tooltip: '添加服务器',
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
            _Section(
              title: '外观',
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined, size: 18), label: Text('深色')),
                  ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined, size: 18), label: Text('浅色')),
                  ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_outlined, size: 18), label: Text('跟随')),
                ],
                selected: {settings.themeMode},
                onSelectionChanged: (value) => settings.setThemeMode(value.first),
              ),
            ),
            const _CacheSection(),
            _Section(
              title: '歌词',
              child: Column(
                children: [
                  _SwitchRow(
                    title: 'LRCLIB',
                    value: settings.lyricsLrclib,
                    onChanged: (value) => settings.setLyricsProvider('lrclib', value),
                  ),
                  _SwitchRow(
                    title: '网易云音乐',
                    value: settings.lyricsNetEase,
                    onChanged: (value) => settings.setLyricsProvider('netease', value),
                  ),
                  _SwitchRow(
                    title: 'lyrics.ovh',
                    value: settings.lyricsOvh,
                    onChanged: (value) => settings.setLyricsProvider('ovh', value),
                  ),
                ],
              ),
            ),
            const _UpdateSection(),
            _Section(
              title: '关于',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(color: colors.accent, borderRadius: BorderRadius.circular(13)),
                        child: Icon(Icons.graphic_eq_rounded, color: colors.onAccent),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('溪音 Rill Beta', style: TextStyle(color: colors.ink, fontWeight: FontWeight.w700, fontSize: 15)),
                          const SizedBox(height: 2),
                          Text('v${context.watch<UpdateService>().currentVersion}', style: TextStyle(color: colors.muted, fontSize: 12)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: () => launchUrl(Uri.parse('https://github.com/${UpdateService.repo}'), mode: LaunchMode.externalApplication),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(Icons.code_rounded, size: 17, color: colors.muted),
                          const SizedBox(width: 8),
                          Text('github.com/${UpdateService.repo}', style: TextStyle(color: colors.muted, fontSize: 12)),
                          const Spacer(),
                          Icon(Icons.open_in_new_rounded, size: 14, color: colors.muted),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('MIT License · 仅供学习使用', style: TextStyle(color: colors.muted, fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServerSummary extends StatelessWidget {
  const _ServerSummary({required this.remote});

  final RemoteLibraryController remote;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final server = remote.active!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: colors.accentSoft, borderRadius: BorderRadius.circular(11)),
            child: Icon(Icons.dns_rounded, size: 18, color: colors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(server.name, style: TextStyle(color: colors.ink, fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(server.baseUrl, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: colors.muted, fontSize: 11)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: colors.accentSoft, borderRadius: BorderRadius.circular(20)),
            child: Text('已连接', style: TextStyle(color: colors.accent, fontSize: 10, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _UpdateSection extends StatelessWidget {
  const _UpdateSection();

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final updates = context.watch<UpdateService>();
    final info = updates.available;
    return _Section(
      title: '软件更新',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('当前版本 ${updates.currentVersion} Beta', style: TextStyle(color: colors.muted, fontSize: 12)),
              const Spacer(),
              TextButton.icon(
                onPressed: updates.checking ? null : () => updates.check(),
                icon: updates.checking
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('检查更新'),
              ),
            ],
          ),
          if (updates.error != null) ...[
            const SizedBox(height: 4),
            Text(updates.error!, style: TextStyle(color: colors.danger, fontSize: 12)),
          ],
          if (info != null) ...[
            const SizedBox(height: 8),
            Text('发现新版本 ${info.version}', style: TextStyle(color: colors.ink, fontSize: 14, fontWeight: FontWeight.w600)),
            if (info.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 120),
                child: SingleChildScrollView(
                  child: Text(info.notes, style: TextStyle(color: colors.muted, fontSize: 12, height: 1.55)),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (updates.downloading) ...[
              LinearProgressIndicator(value: updates.progress > 0 ? updates.progress : null),
              const SizedBox(height: 6),
              Text('正在下载 ${(updates.progress * 100).toStringAsFixed(0)}%', style: TextStyle(color: colors.muted, fontSize: 11)),
            ] else
              FilledButton.icon(
                onPressed: updates.downloadAndInstall,
                icon: const Icon(Icons.system_update_rounded, size: 18),
                label: Text('下载并安装 ${info.version}'),
              ),
          ],
          const SizedBox(height: 4),
          InkWell(
            onTap: () => launchUrl(Uri.parse('https://github.com/${UpdateService.repo}/releases'), mode: LaunchMode.externalApplication),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text('查看发布页', style: TextStyle(color: colors.accent, fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}

class _CacheSection extends StatelessWidget {
  const _CacheSection();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final cache = context.watch<StreamCacheService>();
    final colors = context.rill;
    const limits = [512, 1024, 2048, 4096, 8192];
    final current = limits.contains(settings.streamCacheLimitMb)
        ? settings.streamCacheLimitMb
        : 1024;
    return _Section(
      title: '播放与缓存',
      child: Column(
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text('边听边存', style: TextStyle(color: colors.ink, fontSize: 14)),
            value: settings.streamCacheEnabled,
            onChanged: settings.setStreamCacheEnabled,
          ),
          Row(
            children: [
              Text('缓存上限', style: TextStyle(color: colors.ink, fontSize: 14)),
              const Spacer(),
              DropdownButton<int>(
                value: current,
                underline: const SizedBox.shrink(),
                items: [
                  for (final mb in limits)
                    DropdownMenuItem(value: mb, child: Text('$mb MB')),
                ],
                onChanged: (value) {
                  if (value != null) settings.setStreamCacheLimitMb(value);
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: cache.usageRatio,
              minHeight: 6,
              backgroundColor: colors.surfaceAlt,
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Text(
                '${formatBytes(cache.usageBytes)} / ${cache.limitMb} MB',
                style: TextStyle(color: colors.muted, fontSize: 11.5),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('下载管理')),
                      body: const DownloadsScreen(),
                    ),
                  ),
                ),
                child: const Text('管理'),
              ),
              TextButton(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('清空缓存'),
                      content: const Text('删除全部已缓存的歌曲？'),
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
                  if (confirmed == true) await cache.clear();
                },
                child: const Text('清空'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 17, 18, 18),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(color: colors.ink, fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, required this.value, required this.onChanged});

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(title, style: TextStyle(color: colors.ink, fontSize: 14)),
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}
