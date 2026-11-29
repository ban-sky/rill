import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../state/remote_library_controller.dart';
import '../discover/discover_screen.dart';
import '../library/library_screen.dart';
import '../player/mini_player.dart';
import '../playlists/playlists_screen.dart';
import '../search/search_screen.dart';
import '../servers/server_screen.dart';
import '../settings/settings_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  static const _pages = <Widget>[
    DiscoverScreen(),
    LibraryScreen(),
    PlaylistsScreen(),
    SearchScreen(),
    SettingsScreen(),
  ];

  static const _items = <_NavItem>[
    _NavItem(Icons.explore_outlined, Icons.explore_rounded, '发现'),
    _NavItem(Icons.library_music_outlined, Icons.library_music_rounded, '资料库'),
    _NavItem(Icons.queue_music_outlined, Icons.queue_music_rounded, '歌单'),
    _NavItem(Icons.search_outlined, Icons.search_rounded, '搜索'),
    _NavItem(Icons.tune_outlined, Icons.tune_rounded, '设置'),
  ];

  void _select(int index) {
    if (index == _index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final remote = context.watch<RemoteLibraryController>();
    if (!remote.hasServers) {
      return const _WelcomeScreen();
    }
    final desktop = MediaQuery.sizeOf(context).width >= 920;
    if (!desktop) {
      return Scaffold(
        backgroundColor: colors.canvas,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(index: _index, children: _pages),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.line)),
              ),
              child: NavigationBar(
                height: 62,
                selectedIndex: _index,
                onDestinationSelected: _select,
                destinations: [
                  for (final item in _items)
                    NavigationDestination(
                      icon: Icon(item.icon, size: 22),
                      selectedIcon: Icon(item.selectedIcon, size: 22),
                      label: item.label,
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: colors.canvas,
      body: Row(
        children: [
          SizedBox(
            width: 222,
            child: SafeArea(
              right: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 26),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: colors.accent,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(Icons.graphic_eq_rounded, color: colors.onAccent, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('溪音', style: TextStyle(color: colors.ink, fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 1)),
                            Text('RILL', style: TextStyle(color: colors.muted, fontSize: 8.5, letterSpacing: 2.2)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  for (var index = 0; index < _items.length; index++)
                    _RailItem(
                      item: _items[index],
                      selected: _index == index,
                      onTap: () => _select(index),
                    ),
                  const Spacer(),
                  if (remote.active != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: InkWell(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const ServersScreen()),
                        ),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: colors.line),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.dns_rounded, size: 15, color: colors.accent),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  remote.active!.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: colors.muted, fontSize: 11),
                                ),
                              ),
                              Icon(Icons.unfold_more_rounded, size: 14, color: colors.muted),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          VerticalDivider(width: 1, color: colors.line),
          Expanded(
            child: Column(
              children: [
                Expanded(child: IndexedStack(index: _index, children: _pages)),
                const MiniPlayer(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({required this.item, required this.selected, required this.onTap});

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: selected ? colors.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(selected ? item.selectedIcon : item.icon, size: 19, color: selected ? colors.accent : colors.muted),
                const SizedBox(width: 11),
                Text(
                  item.label,
                  style: TextStyle(
                    color: selected ? colors.ink : colors.muted,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class _WelcomeScreen extends StatelessWidget {
  const _WelcomeScreen();

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      body: Stack(
        children: [
          Positioned(
            top: -160,
            right: -120,
            child: Container(
              width: 420,
              height: 420,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [colors.accent.withValues(alpha: 0.22), colors.canvas.withValues(alpha: 0)]),
              ),
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(color: colors.accent, borderRadius: BorderRadius.circular(18)),
                      child: Icon(Icons.graphic_eq_rounded, color: colors.onAccent, size: 32),
                    ),
                    const SizedBox(height: 26),
                    Text('溪音 Rill', style: TextStyle(color: colors.ink, fontSize: size.width > 700 ? 42 : 34, fontWeight: FontWeight.w700, letterSpacing: 1)),
                    const SizedBox(height: 10),
                    Text(
                      '连接你的音乐服务器，安静地听。',
                      style: TextStyle(color: colors.muted, fontSize: 15, height: 1.6),
                    ),
                    const SizedBox(height: 28),
                    const _WelcomePoint(icon: Icons.dns_outlined, text: 'Navidrome、Airsonic、Subsonic'),
                    const _WelcomePoint(icon: Icons.lyrics_outlined, text: '逐行滚动的歌词'),
                    const _WelcomePoint(icon: Icons.queue_music_rounded, text: '歌单、收藏与完整曲库'),
                    const SizedBox(height: 30),
                    FilledButton.icon(
                      onPressed: () => showAddServerDialog(context),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: Text('连接媒体服务器'),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Rill 不扫描本地文件，也不存储音乐；只作为你的媒体服务器客户端。',
                      style: TextStyle(color: colors.muted, fontSize: 11, height: 1.6),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomePoint extends StatelessWidget {
  const _WelcomePoint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 17, color: colors.accent),
          const SizedBox(width: 10),
          Text(text, style: TextStyle(color: colors.muted, fontSize: 13)),
        ],
      ),
    );
  }
}
