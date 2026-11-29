import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../data/remote/remote_server.dart';
import '../../state/remote_library_controller.dart';
import '../common/widgets.dart';

Future<void> showAddServerDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _AddServerDialog(),
  );
}

class ServersScreen extends StatelessWidget {
  const ServersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final remote = context.watch<RemoteLibraryController>();
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.canvas,
        surfaceTintColor: Colors.transparent,
        title: const Text('媒体服务器'),
        actions: [
          IconButton(
            onPressed: () => showAddServerDialog(context),
            icon: const Icon(Icons.add_rounded),
            tooltip: '添加服务器',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 40),
        children: [
          Text(
            '支持 Navidrome、Airsonic 和其他 Subsonic 兼容服务器。',
            style: TextStyle(color: colors.muted, fontSize: 12, height: 1.55),
          ),
          const SizedBox(height: 16),
          for (final server in remote.servers)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ServerTile(
                server: server,
                active: remote.active?.id == server.id,
                onTap: () async {
                  try {
                    await remote.selectServer(server.id);
                    if (context.mounted) Navigator.pop(context);
                  } catch (error) {
                    if (context.mounted) showRillSnack(context, '$error');
                  }
                },
                onDelete: () => _remove(context, server),
              ),
            ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => showAddServerDialog(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('添加服务器'),
          ),
        ],
      ),
    );
  }

  Future<void> _remove(BuildContext context, RemoteServer server) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('移除服务器'),
        content: Text('从 Rill 中移除「${server.name}」？不会影响服务器上的数据。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('移除')),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<RemoteLibraryController>().removeServer(server.id);
    }
  }
}

class _ServerTile extends StatelessWidget {
  const _ServerTile({required this.server, required this.active, required this.onTap, required this.onDelete});

  final RemoteServer server;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Material(
      color: active ? colors.accentSoft : colors.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 13, 6, 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: active ? colors.accent.withValues(alpha: 0.5) : colors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: active ? colors.accent : colors.surfaceAlt, borderRadius: BorderRadius.circular(11)),
                child: Icon(Icons.dns_rounded, size: 18, color: active ? colors.onAccent : colors.muted),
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
              if (active)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(Icons.check_circle_rounded, color: colors.accent, size: 19),
                ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz_rounded, size: 18, color: colors.muted),
                onSelected: (value) {
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'delete', child: Text('移除服务器')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddServerDialog extends StatefulWidget {
  const _AddServerDialog();

  @override
  State<_AddServerDialog> createState() => _AddServerDialogState();
}

class _AddServerDialogState extends State<_AddServerDialog> {
  final _name = TextEditingController();
  final _url = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final server = RemoteServer.create(
        name: _name.text.trim().isEmpty ? '我的音乐服务器' : _name.text.trim(),
        baseUrl: RemoteServer.normalizeBaseUrl(_url.text),
        username: _username.text.trim(),
        password: _password.text,
      );
      await context.read<RemoteLibraryController>().addServer(server);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return AlertDialog(
      title: const Text('连接音乐服务器'),
      content: SizedBox(
        width: 430,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '填写 Subsonic API 地址和账号，连接后只读取服务器上的音乐。',
                  style: TextStyle(color: colors.muted, fontSize: 12, height: 1.5),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _url,
                  autofillHints: const [AutofillHints.url],
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: '服务器地址', hintText: 'https://music.example.com'),
                  validator: (value) => (value == null || value.trim().isEmpty) ? '请填写服务器地址' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: '显示名称（可选）', hintText: '我的音乐'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _username,
                  autofillHints: const [AutofillHints.username],
                  decoration: const InputDecoration(labelText: '用户名'),
                  validator: (value) => (value == null || value.trim().isEmpty) ? '请填写用户名' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: '密码',
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                    ),
                  ),
                  validator: (value) => (value == null || value.isEmpty) ? '请填写密码' : null,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: colors.danger, fontSize: 12)),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('连接'),
        ),
      ],
    );
  }
}
