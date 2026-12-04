import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../data/remote/remote_media.dart';
import '../../data/remote/remote_server.dart';
import '../../state/remote_library_controller.dart';
import '../discover/discover_screen.dart';
import '../downloads/downloads_screen.dart';
import '../library/favorites_screen.dart';
import '../library/library_screen.dart';
import '../player/desktop_player_bar.dart';
import '../player/mini_player.dart';
import '../playlists/playlist_screen.dart';
import '../playlists/playlists_screen.dart';
import '../search/search_screen.dart';
import '../servers/server_screen.dart';
import '../settings/settings_screen.dart';

enum _DeskSection { discover, library, playlists, favorites, downloads, search, settings }

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  _DeskSection _section = _DeskSection.discover;
  int _libraryTab = 0;

  static const _mobilePages = <Widget>[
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

  void _openDesk(_DeskSection section, {int? libraryTab}) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _section = section;
      if (libraryTab != null) _libraryTab = libraryTab;
    });
  }

  Widget _deskPage() {
    return switch (_section) {
      _DeskSection.discover => const DiscoverScreen(),
      _DeskSection.library => LibraryScreen(
          key: ValueKey('library-$_libraryTab'),
          initialTab: _libraryTab,
        ),
      _DeskSection.playlists => const PlaylistsScreen(),
      _DeskSection.favorites => const FavoritesScreen(),
      _DeskSection.downloads => const DownloadsScreen(),
      _DeskSection.search => const SearchScreen(),
      _DeskSection.settings => const SettingsScreen(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final remote = context.watch<RemoteLibraryController>();
    if (!remote.hasServers) return const _WelcomeScreen();
    final desktop = MediaQuery.sizeOf(context).width >= 920;
    if (!desktop) {
      return Scaffold(
        backgroundColor: colors.canvas,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(index: _index, children: _mobilePages),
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
      body: SafeArea(
        child: Row(
          children: [
            SizedBox(
              width: 248,
              child: _Sidebar(
                section: _section,
                libraryTab: _libraryTab,
                activeServer: remote.active,
                playlists: remote.playlists,
                songCount: remote.songs.length,
                onOpen: _openDesk,
              ),
            ),
            VerticalDivider(width: 1, color: colors.line),
            Expanded(
              child: Column(
                children: [
                  Expanded(child: _deskPage()),
                  const DesktopPlayerBar(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.section,
    required this.libraryTab,
    required this.activeServer,
    required this.playlists,
    required this.songCount,
    required this.onOpen,
  });

  final _DeskSection section;
  final int libraryTab;
  final RemoteServer? activeServer;
  final List<RemotePlaylist> playlists;
  final int songCount;
  final void Function(_DeskSection, {int? libraryTab}) onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
      color: colors.surface,
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.graphic_eq_rounded, color: colors.onAccent, size: 19),
                ),
                const SizedBox(width: 10),
                Text('溪音',
                    style: TextStyle(
                        color: colors.ink, fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 1)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          InkWell(
            onTap: () => onOpen(_DeskSection.search),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 18, color: colors.muted),
                  const SizedBox(width: 8),
                  Text('搜索...', style: TextStyle(color: colors.muted, fontSize: 12.5)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          _SideItem(
            icon: Icons.explore_outlined,
            selectedIcon: Icons.explore_rounded,
            label: '发现',
            selected: section == _DeskSection.discover,
            onTap: () => onOpen(_DeskSection.discover),
          ),
          const SizedBox(height: 18),
          _SectionLabel('资料库'),
          _SideItem(
            icon: Icons.music_note_outlined,
            label: '歌曲',
            selected: section == _DeskSection.library && libraryTab == 0,
            onTap: () => onOpen(_DeskSection.library, libraryTab: 0),
          ),
          _SideItem(
            icon: Icons.album_outlined,
            label: '专辑',
            selected: section == _DeskSection.library && libraryTab == 1,
            onTap: () => onOpen(_DeskSection.library, libraryTab: 1),
          ),
          _SideItem(
            icon: Icons.person_outline_rounded,
            label: '艺人',
            selected: section == _DeskSection.library && libraryTab == 2,
            onTap: () => onOpen(_DeskSection.library, libraryTab: 2),
          ),
          const SizedBox(height: 16),
          _SectionLabel('个人'),
          _SideItem(
            icon: Icons.favorite_border_rounded,
            selectedIcon: Icons.favorite_rounded,
            label: '我的收藏',
            selected: section == _DeskSection.favorites,
            onTap: () => onOpen(_DeskSection.favorites),
          ),
          _SideItem(
            icon: Icons.download_done_outlined,
            label: '歌曲下载',
            selected: section == _DeskSection.downloads,
            onTap: () => onOpen(_DeskSection.downloads),
          ),
          _SideItem(
            icon: Icons.queue_music_outlined,
            label: '我的歌单',
            selected: section == _DeskSection.playlists,
            onTap: () => onOpen(_DeskSection.playlists),
          ),
          if (playlists.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 12, top: 2),
              child: Column(
                children: [
                  for (final playlist in playlists.take(3))
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PlaylistScreen(playlistId: playlist.id),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: Row(
                          children: [
                            Icon(Icons.album_rounded, size: 14, color: colors.muted),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(playlist.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: colors.muted, fontSize: 11.5)),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const Spacer(),
          InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ServersScreen()),
            ),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(color: colors.accentSoft, shape: BoxShape.circle),
                    child: Icon(Icons.dns_rounded, size: 14, color: colors.accent),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(activeServer?.name ?? '未连接',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: colors.ink, fontSize: 11.5, fontWeight: FontWeight.w600)),
                        Text('$songCount 首歌曲',
                            style: TextStyle(color: colors.muted, fontSize: 10)),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: '设置',
                    onPressed: () => onOpen(_DeskSection.settings),
                    icon: Icon(Icons.settings_outlined, size: 18, color: colors.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
      child: Text(text,
          style: TextStyle(color: context.rill.muted, fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 0.6)),
    );
  }
}

class _SideItem extends StatelessWidget {
  const _SideItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedIcon,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: selected ? colors.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7.5),
            child: Row(
              children: [
                Icon(selected ? (selectedIcon ?? icon) : icon,
                    size: 17, color: selected ? colors.accent : colors.muted),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? colors.accent : colors.muted,
                    fontSize: 12.5,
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
    return Scaffold(
      backgroundColor: colors.canvas,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(28),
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
                const SizedBox(height: 24),
                Text('溪音 Rill Beta',
                    style: TextStyle(color: colors.ink, fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: 1)),
                const SizedBox(height: 26),
                FilledButton.icon(
                  onPressed: () => showAddServerDialog(context),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Text('连接媒体服务器'),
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
