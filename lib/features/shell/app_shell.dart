import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/features/home/home_screen.dart';
import 'package:rill/features/library/library_screen.dart';
import 'package:rill/features/online/online_screen.dart';
import 'package:rill/features/player/mini_player.dart';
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
        onOpenSettings: () => _select(3),
        onOpenLibrary: () => _select(1),
      ),
      LibraryScreen(onOpenSettings: () => _select(3)),
      OnlineScreen(onOpenSettings: () => _select(3)),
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
                      const MiniPlayer(),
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
            height: 64,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: '首页',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music_rounded),
                label: '曲库',
              ),
              NavigationDestination(
                icon: Icon(Icons.public_outlined),
                selectedIcon: Icon(Icons.public_rounded),
                label: '在线',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune_rounded),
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
      width: 232,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(right: BorderSide(color: colors.line)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 28, 20, 30),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      size: 21,
                      color: colors.accent,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '溪音',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.5,
                            ),
                      ),
                      Text(
                        'RILL',
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 2.4,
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
              icon: Icons.public_outlined,
              selectedIcon: Icons.public_rounded,
              label: '在线',
              selected: index == 2,
              onTap: () => onSelect(2),
            ),
            _RailItem(
              icon: Icons.tune_outlined,
              selectedIcon: Icons.tune_rounded,
              label: '设置',
              selected: index == 3,
              onTap: () => onSelect(3),
            ),
            const Spacer(),
            if (server.isRunning || server.isStarting)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 20, 12),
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
              padding: const EdgeInsets.fromLTRB(22, 4, 20, 20),
              child: Text(
                '本地优先 · 安静听歌',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 0.3,
                  color: colors.muted.withValues(alpha: 0.8),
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
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
      child: Material(
        color: selected ? colors.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(
                  selected ? selectedIcon : icon,
                  size: 19,
                  color: selected ? colors.accent : colors.muted,
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? colors.accent : colors.ink,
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
