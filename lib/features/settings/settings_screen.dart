import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/core/utils/format.dart';
import 'package:rill/core/utils/platform.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/server/server_service.dart';
import 'package:rill/state/library_controller.dart';
import 'package:rill/state/settings_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _portController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _jamendoController;
  bool _showPassword = false;
  bool _savingServer = false;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    _portController = TextEditingController(text: '${settings.serverPort}');
    _usernameController = TextEditingController(text: settings.serverUsername);
    _passwordController = TextEditingController(text: settings.serverPassword);
    _jamendoController = TextEditingController(text: settings.jamendoClientId);
  }

  @override
  void dispose() {
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _jamendoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final library = context.watch<LibraryController>();
    final server = context.watch<ServerService>();
    final colors = context.rill;

    return Scrollbar(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          context.isCompactLayout ? 20 : 36,
          context.isCompactLayout ? 22 : 32,
          context.isCompactLayout ? 20 : 36,
          48,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '设置',
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                        fontSize: context.isCompactLayout ? 28 : 34,
                      ),
                ),
                const SizedBox(height: 5),
                Text(
                  '外观、音乐库、歌词来源与局域网串流',
                  style: TextStyle(fontSize: 12.5, color: colors.muted),
                ),
                const SizedBox(height: 26),
                _Section(
                  title: '外观',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _FieldLabel('主题'),
                      const SizedBox(height: 9),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SegmentedButton<ThemeMode>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text('跟随系统'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text('浅色'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text('深色'),
                            ),
                          ],
                          selected: {settings.themeMode},
                          onSelectionChanged: (value) {
                            settings.setThemeMode(value.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '浅色主题使用温暖纸色，深色主题保留同样的克制。',
                        style: TextStyle(fontSize: 11.5, color: colors.muted),
                      ),
                    ],
                  ),
                ),
                _Section(
                  title: '音乐库',
                  subtitle: '所有文件都留在这台设备上',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (settings.libraryFolders.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: colors.surfaceAlt,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '还没有音乐文件夹。添加后，溪音会读取歌曲标签、封面与内嵌歌词。',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.6,
                              color: colors.muted,
                            ),
                          ),
                        )
                      else
                        for (final folder in settings.libraryFolders)
                          _FolderRow(
                            path: folder,
                            onRemove: () => settings.removeLibraryFolder(folder),
                          ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _addFolder,
                            icon: const Icon(Icons.create_new_folder_outlined, size: 17),
                            label: const Text('选择文件夹'),
                          ),
                          TextButton.icon(
                            onPressed: _addFolderManually,
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('手动输入路径'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _SwitchRow(
                        title: '启动时自动扫描',
                        subtitle: '仅当已有音乐文件夹时生效',
                        value: settings.scanOnLaunch,
                        onChanged: settings.setScanOnLaunch,
                      ),
                      const SizedBox(height: 6),
                      _SwitchRow(
                        title: '整理时保留未知标签',
                        subtitle: '缺失的艺人或专辑会归入“未知”',
                        value: true,
                        onChanged: null,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          FilledButton.icon(
                            onPressed: library.isScanning ? null : library.scan,
                            icon: library.isScanning
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.refresh_rounded, size: 17),
                            label: Text(library.isScanning ? '正在扫描' : '立即扫描'),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              library.lastScanAtMs == 0
                                  ? '还没有扫描过'
                                  : '上次扫描：${formatDate(DateTime.fromMillisecondsSinceEpoch(library.lastScanAtMs))}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: colors.muted,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: library.tracks.isEmpty ? null : _clearLibrary,
                            style: TextButton.styleFrom(
                              foregroundColor: colors.danger,
                            ),
                            child: const Text('清空曲库'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _Section(
                  title: '歌词',
                  subtitle: '按顺序尝试，找到即停止',
                  child: Column(
                    children: [
                      _SwitchRow(
                        title: 'LRCLIB',
                        subtitle: '开放歌词库，支持逐行同步歌词',
                        value: settings.lyricsLrclib,
                        onChanged: (value) =>
                            settings.setLyricsProvider('lrclib', value),
                      ),
                      _SwitchRow(
                        title: '网易云音乐',
                        subtitle: '公开搜索与歌词接口，可能受频率限制',
                        value: settings.lyricsNetEase,
                        onChanged: (value) =>
                            settings.setLyricsProvider('netease', value),
                      ),
                      _SwitchRow(
                        title: 'lyrics.ovh',
                        subtitle: '纯文本歌词后备来源',
                        value: settings.lyricsOvh,
                        onChanged: (value) =>
                            settings.setLyricsProvider('ovh', value),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '本地 .lrc 文件与歌曲内嵌歌词总会优先使用。',
                        style: TextStyle(fontSize: 11.5, color: colors.muted),
                      ),
                    ],
                  ),
                ),
                _Section(
                  title: '在线音乐',
                  subtitle: '仅接入公开、合法授权的曲库',
                  child: Column(
                    children: [
                      _SwitchRow(
                        title: 'Audius',
                        subtitle: '独立音乐，完整播放',
                        value: settings.onlineAudius,
                        onChanged: (value) =>
                            settings.setOnlineProvider('audius', value),
                      ),
                      _SwitchRow(
                        title: 'iTunes',
                        subtitle: '30 秒试听片段',
                        value: settings.onlineItunes,
                        onChanged: (value) =>
                            settings.setOnlineProvider('itunes', value),
                      ),
                      _SwitchRow(
                        title: 'Internet Archive',
                        subtitle: '公共领域录音，完整播放',
                        value: settings.onlineArchive,
                        onChanged: (value) =>
                            settings.setOnlineProvider('archive', value),
                      ),
                      _SwitchRow(
                        title: 'Jamendo',
                        subtitle: 'CC 授权音乐，需要免费 Client ID',
                        value: settings.onlineJamendo,
                        onChanged: (value) =>
                            settings.setOnlineProvider('jamendo', value),
                      ),
                      if (settings.onlineJamendo) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _jamendoController,
                          onSubmitted: (value) async {
                            await settings.setJamendoClientId(value);
                            if (context.mounted) {
                              showRillSnack(context, 'Jamendo Client ID 已保存');
                            }
                          },
                          decoration: InputDecoration(
                            labelText: 'Jamendo Client ID',
                            hintText: '在 developer.jamendo.com 免费申请',
                            isDense: true,
                            suffixIcon: IconButton(
                              tooltip: '保存',
                              onPressed: () async {
                                await settings.setJamendoClientId(
                                  _jamendoController.text,
                                );
                                if (context.mounted) {
                                  showRillSnack(context, 'Jamendo Client ID 已保存');
                                }
                              },
                              icon: const Icon(Icons.check_rounded, size: 18),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        '在线内容版权归来源平台与创作者所有，仅供学习体验。',
                        style: TextStyle(fontSize: 11.5, color: colors.muted),
                      ),
                    ],
                  ),
                ),
                _Section(
                  title: '局域网串流',
                  subtitle: 'Subsonic 兼容服务',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SwitchRow(
                        title: '启用服务',
                        subtitle: '让手机、平板或其他播放器访问溪音曲库',
                        value: settings.serverEnabled,
                        onChanged: (value) => server.setEnabled(value),
                      ),
                      const SizedBox(height: 12),
                      _ServerStatus(server: server),
                      if (server.error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          server.error!,
                          style: TextStyle(fontSize: 11.5, color: colors.danger),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _portController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: '端口',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: _usernameController,
                              decoration: const InputDecoration(
                                labelText: '用户名',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _passwordController,
                        obscureText: !_showPassword,
                        decoration: InputDecoration(
                          labelText: '密码',
                          isDense: true,
                          suffixIcon: IconButton(
                            tooltip: _showPassword ? '隐藏密码' : '显示密码',
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                            icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          FilledButton.icon(
                            onPressed: _savingServer ? null : _saveServer,
                            icon: _savingServer
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.check_rounded, size: 17),
                            label: const Text('保存连接设置'),
                          ),
                          const SizedBox(width: 10),
                          if (server.isRunning)
                            OutlinedButton.icon(
                              onPressed: () => _showQr(server),
                              icon: const Icon(Icons.qr_code_2_rounded, size: 17),
                              label: const Text('二维码'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '在支持 Subsonic 的客户端中填写服务器地址、用户名和密码即可。'
                        '手机与电脑需要处在同一个局域网；首次使用时请在系统防火墙中允许访问。',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.7,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                _Section(
                  title: '关于',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: colors.accentSoft,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              Icons.graphic_eq_rounded,
                              color: colors.accent,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '溪音 Rill',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  '版本 1.0.0 · MIT License',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '一个安静、克制的本地音乐库与流媒体工具。'
                        '不收集监听数据，不上传音乐文件，不包含广告。',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.7,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addFolder() async {
    try {
      final path = await FilePicker.getDirectoryPath(
        dialogTitle: '选择音乐文件夹',
      );
      if (path == null || path.isEmpty || !mounted) return;
      await context.read<SettingsController>().addLibraryFolder(path);
      if (mounted) {
        showRillSnack(context, '已添加文件夹，可以开始扫描了');
      }
    } catch (error) {
      if (mounted) {
        showRillSnack(context, '无法打开文件夹选择器：$error');
      }
    }
  }

  Future<void> _addFolderManually() async {
    final controller = TextEditingController(
      text: defaultMusicDirectory() ?? '',
    );
    final path = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('输入音乐文件夹路径'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: r'例如 D:\Music 或 /storage/emulated/0/Music',
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('添加'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (path == null || path.trim().isEmpty || !mounted) return;
    await context.read<SettingsController>().addLibraryFolder(path);
    if (mounted) {
      showRillSnack(context, '已添加文件夹');
    }
  }

  Future<void> _clearLibrary() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清空曲库？'),
        content: const Text('只会清除溪音保存的索引和封面缓存，不会删除你的音乐文件。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: context.rill.danger,
            ),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<LibraryController>().clearCache();
    if (mounted) showRillSnack(context, '曲库索引已清空');
  }

  Future<void> _saveServer() async {
    final settings = context.read<SettingsController>();
    final server = context.read<ServerService>();
    final port = int.tryParse(_portController.text.trim());
    if (port == null || port < 1024 || port > 65535) {
      showRillSnack(context, '端口需要是 1024–65535 之间的数字');
      return;
    }
    if (_usernameController.text.trim().isEmpty) {
      showRillSnack(context, '用户名不能为空');
      return;
    }
    if (_passwordController.text.trim().length < 4) {
      showRillSnack(context, '密码至少需要 4 个字符');
      return;
    }
    setState(() => _savingServer = true);
    try {
      await settings.setServerPort(port);
      await settings.setServerUsername(_usernameController.text);
      await settings.setServerPassword(_passwordController.text);
      if (settings.serverEnabled) {
        await server.restart();
      }
      if (mounted) {
        showRillSnack(context, '连接设置已保存');
      }
    } finally {
      if (mounted) setState(() => _savingServer = false);
    }
  }

  void _showQr(ServerService server) {
    final url = server.baseUrl ?? server.localUrl;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('连接信息'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: QrImageView(
                data: url,
                size: 180,
                backgroundColor: Colors.white,
                padding: EdgeInsets.zero,
              ),
            ),
            const SizedBox(height: 14),
            SelectableText(
              url,
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 6),
            Text(
              '用户名 ${server.username} · 密码已隐藏',
              style: const TextStyle(fontSize: 11.5),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (mounted && dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
                showRillSnack(context, '服务器地址已复制');
              }
            },
            child: const Text('复制地址'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, this.subtitle, required this.child});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (subtitle != null) ...[
              const SizedBox(height: 3),
              Text(
                subtitle!,
                style: TextStyle(fontSize: 11.8, color: colors.muted),
              ),
            ],
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: context.rill.muted,
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11.5, color: colors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _FolderRow extends StatelessWidget {
  const _FolderRow({required this.path, required this.onRemove});

  final String path;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.folder_outlined, size: 17, color: colors.muted),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              path,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: colors.ink,
                fontFeatures: const [],
              ),
            ),
          ),
          IconButton(
            tooltip: '移除',
            onPressed: onRemove,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close_rounded, size: 16, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

class _ServerStatus extends StatelessWidget {
  const _ServerStatus({required this.server});

  final ServerService server;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final running = server.isRunning;
    final text = server.isStarting
        ? '正在启动…'
        : running
            ? '运行中'
            : server.enabled
                ? '已启用，但服务未运行'
                : '未启用';
    final url = server.baseUrl ?? server.localUrl;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: running ? colors.accent : colors.muted,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                text,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              if (running)
                IconButton(
                  tooltip: '复制地址',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: url));
                    if (context.mounted) {
                      showRillSnack(context, '服务器地址已复制');
                    }
                  },
                  icon: const Icon(Icons.copy_rounded, size: 16),
                ),
            ],
          ),
          const SizedBox(height: 5),
          SelectableText(
            running ? url : '启用后在这里显示可访问地址',
            style: TextStyle(
              fontSize: 12,
              color: running ? colors.accent : colors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
