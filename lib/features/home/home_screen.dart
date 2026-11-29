import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/app_theme.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/core/utils/format.dart';
import 'package:rill/data/models/album.dart';
import 'package:rill/features/artist/artist_screen.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/features/library/album_screen.dart';
import 'package:rill/features/player/player_screen.dart';
import 'package:rill/state/library_controller.dart';
import 'package:rill/state/player_controller.dart';
import 'package:rill/state/settings_controller.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onOpenSettings,
    required this.onOpenLibrary,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryController>();
    final settings = context.watch<SettingsController>();
    final colors = context.rill;

    return Scrollbar(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          context.isCompactLayout ? 20 : 36,
          context.isCompactLayout ? 22 : 34,
          context.isCompactLayout ? 20 : 36,
          40,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _GreetingHeader(
                  songCount: library.tracks.length,
                  onSettings: onOpenSettings,
                ),
                if (library.isScanning) ...[
                  const SizedBox(height: 20),
                  _ScanBanner(library: library),
                ],
                if (library.error != null) ...[
                  const SizedBox(height: 16),
                  _ErrorBanner(
                    message: library.error!,
                    onClose: library.clearError,
                  ),
                ],
                const SizedBox(height: 26),
                if (library.isLoading)
                  const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (library.tracks.isEmpty)
                  _EmptyLibrary(
                    folderCount: settings.libraryFolders.length,
                    onOpenSettings: onOpenSettings,
                    onScan: library.scan,
                  )
                else
                  _LibraryOverview(
                    library: library,
                    onOpenLibrary: onOpenLibrary,
                    colors: colors,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({
    required this.songCount,
    required this.onSettings,
  });

  final int songCount;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final hour = DateTime.now().hour;
    final greeting = hour < 6
        ? '夜深了'
        : hour < 12
            ? '早上好'
            : hour < 18
                ? '下午好'
                : '晚上好';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      fontSize: context.isCompactLayout ? 28 : 34,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                songCount == 0 ? '把喜欢的音乐收进一个安静的地方。' : '今天想听点什么？',
                style: TextStyle(fontSize: 13.5, color: colors.muted),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: '设置',
          onPressed: onSettings,
          icon: const Icon(Icons.tune_rounded, size: 21),
        ),
      ],
    );
  }
}

class _ScanBanner extends StatelessWidget {
  const _ScanBanner({required this.library});

  final LibraryController library;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final progress = library.progress;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  value: progress?.fraction,
                ),
              ),
              const SizedBox(width: 10),
              Text('正在扫描音乐库', style: Theme.of(context).textTheme.labelLarge),
              const Spacer(),
              TextButton(
                onPressed: library.cancelScan,
                child: const Text('取消'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: progress?.fraction,
            minHeight: 2,
            backgroundColor: colors.line,
            valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
          ),
          if (progress != null) ...[
            const SizedBox(height: 7),
            Text(
              '${progress.processed} / ${progress.total}  ·  ${progress.current}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: colors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: colors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.danger.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 17, color: colors.danger),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12, color: colors.danger),
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, size: 16, color: colors.danger),
          ),
        ],
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({
    required this.folderCount,
    required this.onOpenSettings,
    required this.onScan,
  });

  final int folderCount;
  final VoidCallback onOpenSettings;
  final Future<void> Function({bool force}) onScan;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Icons.library_music_rounded,
                  color: colors.accent,
                  size: 25,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '从本地音乐开始',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Text(
                  '添加一个存放音乐的文件夹，溪音会读取歌曲标签、内嵌封面和歌词。'
                  '所有文件都留在你的电脑或手机上。',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.7,
                    color: colors.muted,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: onOpenSettings,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(folderCount == 0 ? '添加音乐文件夹' : '管理音乐文件夹'),
                  ),
                  if (folderCount > 0)
                    OutlinedButton.icon(
                      onPressed: () => onScan(),
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: const Text('立即扫描'),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 760 ? 3 : 1;
            final itemWidth = (width - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _FeatureCard(
                  width: itemWidth,
                  icon: Icons.album_rounded,
                  title: '本地曲库',
                  description: 'FLAC、MP3、M4A、OGG 等常见格式，自动整理专辑与艺人。',
                ),
                _FeatureCard(
                  width: itemWidth,
                  icon: Icons.lyrics_rounded,
                  title: '多源歌词',
                  description: '本地 LRC、内嵌歌词，以及 LRCLIB、网易云、lyrics.ovh。',
                ),
                _FeatureCard(
                  width: itemWidth,
                  icon: Icons.lan_rounded,
                  title: '局域网串流',
                  description: '内置 Subsonic 兼容服务，手机和其他播放器都能接入。',
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.width,
    required this.icon,
    required this.title,
    required this.description,
  });

  final double width;
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: colors.accent),
            const SizedBox(height: 14),
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 5),
            Text(
              description,
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: colors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryOverview extends StatelessWidget {
  const _LibraryOverview({
    required this.library,
    required this.onOpenLibrary,
    required this.colors,
  });

  final LibraryController library;
  final VoidCallback onOpenLibrary;
  final RillColors colors;

  @override
  Widget build(BuildContext context) {
    final recentAlbums = _recentAlbums(library);
    final artists = library.artists.take(10).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _NowPlayingHero(library: library),
        const SizedBox(height: 16),
        _LibraryLine(library: library),
        Row(
          children: [
            FilledButton.icon(
              onPressed: () => _playRandom(context, library),
              icon: const Icon(Icons.shuffle_rounded, size: 18),
              label: const Text('随机播放'),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: library.scan,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('重新扫描'),
            ),
          ],
        ),
        const SizedBox(height: 36),
        SectionHeader(
          title: '最近添加',
          subtitle: '按加入曲库的时间排列',
          action: TextButton(
            onPressed: onOpenLibrary,
            child: const Text('全部曲库'),
          ),
        ),
        SizedBox(
          height: 188,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: recentAlbums.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final album = recentAlbums[index];
              return SizedBox(
                width: 138,
                child: AlbumCard(
                  album: album,
                  onTap: () => _openAlbum(context, album),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 32),
        SectionHeader(
          title: '专辑',
          subtitle: '${library.albums.length} 张专辑',
          action: TextButton(
            onPressed: onOpenLibrary,
            child: const Text('查看全部'),
          ),
        ),
        _AlbumGrid(albums: library.albums.take(8).toList()),
        if (artists.isNotEmpty) ...[
          const SizedBox(height: 32),
          SectionHeader(
            title: '艺人',
            subtitle: '${library.artists.length} 位艺人',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final artist in artists)
                ArtistChip(
                  artist: artist,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ArtistScreen(artistId: artist.id),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  List<Album> _recentAlbums(LibraryController library) {
    final seen = <String>{};
    final albums = <Album>[];
    for (final track in library.recentTracks) {
      final id = track.albumId;
      if (id == null || !seen.add(id)) continue;
      final album = library.albumById(id);
      if (album != null) albums.add(album);
      if (albums.length >= 12) break;
    }
    return albums;
  }

  void _openAlbum(BuildContext context, Album album) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AlbumScreen(albumId: album.id),
      ),
    );
  }

  void _playRandom(BuildContext context, LibraryController library) {
    final tracks = [...library.songs];
    if (tracks.isEmpty) return;
    tracks.shuffle(Random());
    context.read<PlayerController>().playQueue(tracks);
  }
}

class _NowPlayingHero extends StatelessWidget {
  const _NowPlayingHero({required this.library});

  final LibraryController library;

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerController>();
    final current = player.current;
    final colors = context.rill;

    if (current == null) {
      return _QuietStart(library: library);
    }

    final compact = context.isCompactLayout;
    final artSize = compact ? 112.0 : 188.0;
    final duration = player.duration;
    final fraction = duration.inMilliseconds <= 0
        ? 0.0
        : (player.position.inMilliseconds / duration.inMilliseconds).clamp(
            0.0,
            1.0,
          );

    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.line),
      ),
      child: InkWell(
        onTap: () => openPlayer(context),
        child: Padding(
          padding: EdgeInsets.all(compact ? 16 : 22),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CoverArt(
                filePath: current.coverPath,
                url: current.coverUrl,
                size: artSize,
                radius: 16,
              ),
              SizedBox(width: compact ? 16 : 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '正在播放',
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 2.2,
                        fontWeight: FontWeight.w600,
                        color: colors.accent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      current.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontSize: compact ? 19 : 25,
                            height: 1.2,
                          ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      [current.artist, current.album]
                          .where((item) => item.isNotEmpty)
                          .join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 12 : 13,
                        color: colors.muted,
                      ),
                    ),
                    SizedBox(height: compact ? 12 : 20),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: fraction,
                        minHeight: 3,
                        backgroundColor: colors.line,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Text(
                          formatDuration(player.position),
                          style: TextStyle(fontSize: 10, color: colors.muted),
                        ),
                        const Spacer(),
                        Text(
                          formatDuration(duration),
                          style: TextStyle(fontSize: 10, color: colors.muted),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 8 : 12),
                    Row(
                      children: [
                        _RoundPlayButton(
                          playing: player.playing,
                          onPressed: player.togglePlay,
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: '下一首',
                          onPressed: player.next,
                          icon: const Icon(Icons.skip_next_rounded, size: 22),
                        ),
                        const Spacer(),
                        if (!compact)
                          TextButton.icon(
                            onPressed: () => openPlayer(context),
                            icon: const Icon(Icons.open_in_full_rounded, size: 14),
                            label: const Text('打开播放器'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundPlayButton extends StatelessWidget {
  const _RoundPlayButton({required this.playing, required this.onPressed});

  final bool playing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return SizedBox(
      width: 46,
      height: 46,
      child: Material(
        color: colors.accent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            color: colors.onAccent,
            size: 26,
          ),
        ),
      ),
    );
  }
}

class _QuietStart extends StatelessWidget {
  const _QuietStart({required this.library});

  final LibraryController library;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final album = library.albums.isEmpty ? null : library.albums.first;
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Row(
          children: [
            if (album != null)
              CoverArt(
                filePath: album.coverPath,
                url: album.coverUrl,
                size: context.isCompactLayout ? 92 : 132,
                radius: 16,
              ),
            if (album != null) const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '给自己留一张唱片的时间',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '不用挑选，让溪音从曲库里随手放一首。',
                    style: TextStyle(fontSize: 12.5, color: colors.muted),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () {
                      final tracks = [...library.songs]..shuffle();
                      if (tracks.isEmpty) return;
                      context.read<PlayerController>().playQueue(tracks);
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('随便听听'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryLine extends StatelessWidget {
  const _LibraryLine({required this.library});

  final LibraryController library;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final parts = [
      '${formatCount(library.tracks.length)} 首歌曲',
      '${formatCount(library.albums.length)} 张专辑',
      '${formatCount(library.artists.length)} 位艺人',
      formatTotalDuration(library.totalDuration),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        parts.join('   ·   '),
        style: TextStyle(fontSize: 11.5, color: colors.muted),
      ),
    );
  }
}

class _AlbumGrid extends StatelessWidget {
  const _AlbumGrid({required this.albums});

  final List<Album> albums;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 900
            ? 5
            : width >= 620
                ? 4
                : 2;
        final itemWidth = (width - (columns - 1) * 14) / columns;
        return Wrap(
          spacing: 14,
          runSpacing: 20,
          children: [
            for (final album in albums)
              SizedBox(
                width: itemWidth,
                child: AlbumCard(
                  album: album,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => AlbumScreen(albumId: album.id),
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
