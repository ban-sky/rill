import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/features/home/home_screen.dart';
import 'package:rill/features/library/library_screen.dart';
import 'package:rill/features/online/online_screen.dart';
import 'package:rill/features/player/mini_player.dart';
import 'package:rill/features/servers/servers_screen.dart';
import 'package:rill/features/settings/settings_screen.dart';
import 'package:rill/server/server_service.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _select(int index) {
    if (_index == index) return;
    FocusScope.of(context).unfocus();
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final pages = <Widget>[
      HomeScreen(
        onOpenSettings: () => _select(4),
        onOpenLibrary: () => _select(1),
      ),
      LibraryScreen(onOpenSettings: () => _select(4)),
      const ServersScreen(),
      OnlineScreen(onOpenSettings: () => _select(4)),
      const SettingsScreen(),
    ];

    return Scaffold(
      backgroundColor: colors.canvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          if (wide) {
            return Row(
              children: [
                _DesktopRail(index: _index, onSelect: _select),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: IndexedStack(index: _index, children: pages),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        child: const MiniPlayer(),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }
          return SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: IndexedStack(index: _index, children: pages),
                ),
                const MiniPlayer(),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 900) return const SizedBox.shrink();
          return NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            height: 62,
            backgroundColor: colors.surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: colors.accentSoft,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined, size: 21),
                selectedIcon: Icon(Icons.home_rounded, size: 21),
                label: '首页',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined, size: 21),
                selectedIcon: Icon(Icons.library_music_rounded, size: 21),
                label: '曲库',
              ),
              NavigationDestination(
                icon: Icon(Icons.dns_outlined, size: 21),
                selectedIcon: Icon(Icons.dns_rounded, size: 21),
                label: '服务器',
              ),
              NavigationDestination(
                icon: Icon(Icons.public_outlined, size: 21),
                selectedIcon: Icon(Icons.public_rounded, size: 21),
                label: '在线',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_outlined, size: 21),
                selectedIcon: Icon(Icons.tune_rounded, size: 21),
                label: '设置',
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DesktopRail extends StatelessWidget {
  const _DesktopRail({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final server = context.watch<ServerService>();
    return Container(
      width: 216,
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(right: BorderSide(color: colors.line)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 30, 20, 34),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colors.accent,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      size: 20,
                      color: colors.onAccent,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '溪音',
                        style: TextStyle(
                          color: colors.ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.8,
                        ),
                      ),
                      Text(
                        'RILL',
                        style: TextStyle(
                          fontSize: 8.5,
                          letterSpacing: 2.6,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _RailItem(
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_rounded,
              label: '首页',
              selected: index == 0,
              onTap: () => onSelect(0),
            ),
            _RailItem(
              icon: Icons.library_music_outlined,
              selectedIcon: Icons.library_music_rounded,
              label: '曲库',
              selected: index == 1,
              onTap: () => onSelect(1),
            ),
            _RailItem(
              icon: Icons.dns_outlined,
              selectedIcon: Icons.dns_rounded,
              label: '服务器',
              selected: index == 2,
              onTap: () => onSelect(2),
            ),
            _RailItem(
              icon: Icons.public_outlined,
              selectedIcon: Icons.public_rounded,
              label: '在线',
              selected: index == 3,
              onTap: () => onSelect(3),
            ),
            _RailItem(
              icon: Icons.tune_outlined,
              selectedIcon: Icons.tune_rounded,
              label: '设置',
              selected: index == 4,
              onTap: () => onSelect(4),
            ),
            const Spacer(),
            if (server.isRunning || server.isStarting)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 20, 14),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        server.isStarting ? '串流启动中…' : '串流已开启',
                        style: TextStyle(fontSize: 10.5, color: colors.muted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 20, 22),
              child: Text(
                '本地优先 · 安静听歌',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 0.3,
                  color: colors.muted.withValues(alpha: 0.75),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
      child: Material(
        color: selected ? colors.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Row(
              children: [
                Icon(
                  selected ? selectedIcon : icon,
                  size: 18,
                  color: selected ? colors.accent : colors.muted,
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? colors.ink : colors.muted,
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
