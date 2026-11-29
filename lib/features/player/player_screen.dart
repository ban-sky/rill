import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart' hide RepeatMode;
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../core/utils/format.dart';
import '../../data/models/lyrics.dart';
import '../../data/models/track.dart';
import '../../state/player_controller.dart';
import '../../state/remote_library_controller.dart';
import '../common/widgets.dart';
import '../playlists/add_to_playlist.dart';

void openPlayer(BuildContext context) {
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      pageBuilder: (_, animation, __) => const PlayerScreen(),
      transitionsBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(curved),
          child: FadeTransition(opacity: curved, child: child),
        );
      },
      transitionDuration: const Duration(milliseconds: 280),
    ),
  );
}

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  double? _dragValue;
  bool _lyricsMode = false;

  void _seekTo(double value, PlayerController player) {
    player.seek(Duration(milliseconds: (value * player.duration.inMilliseconds).round()));
    setState(() => _dragValue = null);
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerController>();
    final current = player.current;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      backgroundColor: const Color(0xFF0D0E0C),
      body: Stack(
        fit: StackFit.expand,
        children: [
          _AmbientBackground(coverUrl: current?.coverUrl),
          SafeArea(
            child: current == null
                ? _EmptyPlayer(onClose: () => Navigator.of(context).maybePop())
                : Column(
                    children: [
                      _PlayerHeader(player: player, lyricsMode: _lyricsMode, onToggleLyrics: () => setState(() => _lyricsMode = !_lyricsMode)),
                      Expanded(
                        child: wide
                            ? _WidePlayer(
                                player: player,
                                dragValue: _dragValue,
                                onDrag: (value) => setState(() => _dragValue = value),
                                onDragEnd: (value) => _seekTo(value, player),
                              )
                            : AnimatedSwitcher(
                                duration: const Duration(milliseconds: 280),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                child: _lyricsMode
                                    ? _LyricsPanel(
                                        key: const ValueKey('lyrics'),
                                        lyrics: player.lyrics,
                                        loading: player.lyricsLoading,
                                        position: player.position,
                                        onRetry: player.reloadLyrics,
                                        fullScreen: true,
                                      )
                                    : _ArtworkPanel(
                                        key: const ValueKey('artwork'),
                                        player: player,
                                      ),
                              ),
                      ),
                      _BottomSection(
                        player: player,
                        dragValue: _dragValue,
                        onDrag: (value) => setState(() => _dragValue = value),
                        onDragEnd: (value) => _seekTo(value, player),
                        lyricsMode: _lyricsMode,
                        onToggleLyrics: () => setState(() => _lyricsMode = !_lyricsMode),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPlayer extends StatelessWidget {
  const _EmptyPlayer({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(onPressed: onClose, icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white)),
        ),
        const Expanded(
          child: Center(
            child: Text('还没有正在播放的歌曲', style: TextStyle(color: Colors.white70, fontSize: 15)),
          ),
        ),
      ],
    );
  }
}

class _AmbientBackground extends StatelessWidget {
  const _AmbientBackground({required this.coverUrl});

  final String? coverUrl;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF0D0E0C)),
        if (coverUrl != null && coverUrl!.isNotEmpty)
          Image.network(
            coverUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            color: Colors.black.withValues(alpha: 0.62),
            colorBlendMode: BlendMode.darken,
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x99060706),
                Color(0xCC0D0E0C),
                Color(0xFF0D0E0C),
              ],
              stops: [0.0, 0.44, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}

class _PlayerHeader extends StatelessWidget {
  const _PlayerHeader({required this.player, required this.lyricsMode, required this.onToggleLyrics});

  final PlayerController player;
  final bool lyricsMode;
  final VoidCallback onToggleLyrics;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 14, 2),
      child: Row(
        children: [
          IconButton(
            tooltip: '收起',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 28, color: Colors.white),
          ),
          Expanded(
            child: Column(
              children: [
                const Text('正在播放', style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1.2)),
                const SizedBox(height: 3),
                Text(
                  (player.current?.provider ?? '').isNotEmpty ? player.current!.provider! : '溪音 Rill',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white38, fontSize: 10.5),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: lyricsMode ? '封面' : '歌词',
            onPressed: onToggleLyrics,
            icon: Icon(lyricsMode ? Icons.album_outlined : Icons.lyrics_outlined, color: Colors.white70),
          ),
          IconButton(
            tooltip: '播放队列',
            onPressed: () => showQueueSheet(context),
            icon: const Icon(Icons.queue_music_rounded, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _WidePlayer extends StatelessWidget {
  const _WidePlayer({
    required this.player,
    required this.dragValue,
    required this.onDrag,
    required this.onDragEnd,
  });

  final PlayerController player;
  final double? dragValue;
  final ValueChanged<double> onDrag;
  final ValueChanged<double> onDragEnd;

  @override
  Widget build(BuildContext context) {
    final track = player.current!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(54, 10, 54, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 390,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 350),
                    child: _Artwork(track: track),
                  ),
                ),
                const SizedBox(height: 24),
                _TitleBlock(track: track),
                const SizedBox(height: 16),
                _ProgressBar(player: player, dragValue: dragValue, onDrag: onDrag, onDragEnd: onDragEnd),
                const SizedBox(height: 4),
                _TransportControls(player: player),
              ],
            ),
          ),
          const SizedBox(width: 54),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: _LyricsPanel(
                lyrics: player.lyrics,
                loading: player.lyricsLoading,
                position: player.position,
                onRetry: player.reloadLyrics,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArtworkPanel extends StatelessWidget {
  const _ArtworkPanel({super.key, required this.player});

  final PlayerController player;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = min(constraints.maxWidth - 72, constraints.maxHeight - 12).clamp(170.0, 360.0).toDouble();
        return Center(
          child: _Artwork(track: player.current!, size: size),
        );
      },
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.track, this.size});

  final Track track;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final artwork = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            blurRadius: 40,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: CoverArt(url: track.coverUrl, size: size, radius: 22, icon: Icons.graphic_eq_rounded),
    );
    if (size != null) return SizedBox(width: size, height: size, child: artwork);
    return AspectRatio(aspectRatio: 1, child: artwork);
  }
}

class _BottomSection extends StatelessWidget {
  const _BottomSection({
    required this.player,
    required this.dragValue,
    required this.onDrag,
    required this.onDragEnd,
    required this.lyricsMode,
    required this.onToggleLyrics,
  });

  final PlayerController player;
  final double? dragValue;
  final ValueChanged<double> onDrag;
  final ValueChanged<double> onDragEnd;
  final bool lyricsMode;
  final VoidCallback onToggleLyrics;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (wide) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 6, 22, 8 + MediaQuery.paddingOf(context).bottom * 0.2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TitleBlock(track: player.current!, compact: true),
          const SizedBox(height: 4),
          _ProgressBar(player: player, dragValue: dragValue, onDrag: onDrag, onDragEnd: onDragEnd, compact: true),
          _TransportControls(player: player, compact: true),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: lyricsMode ? '显示封面' : '显示歌词',
                onPressed: onToggleLyrics,
                icon: Icon(lyricsMode ? Icons.album_outlined : Icons.lyrics_outlined, color: Colors.white54, size: 21),
              ),
              IconButton(
                tooltip: '收藏',
                onPressed: () => _toggleStar(context, player.current!),
                icon: Icon(
                  context.watch<RemoteLibraryController>().isStarred(player.current!) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: context.watch<RemoteLibraryController>().isStarred(player.current!) ? const Color(0xFFE6A6A0) : Colors.white54,
                  size: 21,
                ),
              ),
              IconButton(
                tooltip: '添加到歌单',
                onPressed: () => showAddToPlaylistSheet(context, player.current!),
                icon: const Icon(Icons.playlist_add_rounded, color: Colors.white54, size: 22),
              ),
              IconButton(
                tooltip: '播放队列',
                onPressed: () => showQueueSheet(context),
                icon: const Icon(Icons.queue_music_rounded, color: Colors.white54, size: 22),
              ),
              IconButton(
                tooltip: player.volume > 0 ? '静音' : '取消静音',
                onPressed: player.toggleMute,
                icon: Icon(player.volume > 0 ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: Colors.white54, size: 21),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _toggleStar(BuildContext context, Track track) async {
    try {
      await context.read<RemoteLibraryController>().toggleStar(track);
    } catch (error) {
      if (context.mounted) showRillSnack(context, '$error');
    }
  }
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.track, this.compact = false});

  final Track track;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final remote = context.watch<RemoteLibraryController>();
    final starred = remote.isStarred(track);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white, fontSize: compact ? 16 : 24, fontWeight: FontWeight.w700, height: 1.2),
              ),
              const SizedBox(height: 4),
              Text(
                track.displayArtist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white54, fontSize: 12.5),
              ),
            ],
          ),
        ),
        if (!compact) ...[
          IconButton(
            tooltip: starred ? '取消收藏' : '收藏',
            onPressed: () async {
              try {
                await remote.toggleStar(track);
              } catch (error) {
                if (context.mounted) showRillSnack(context, '$error');
              }
            },
            icon: Icon(
              starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: starred ? const Color(0xFFE6A6A0) : Colors.white54,
              size: 22,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: '更多',
            icon: const Icon(Icons.more_horiz_rounded, color: Colors.white54),
            onSelected: (value) {
              if (value == 'playlist') showAddToPlaylistSheet(context, track);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'playlist', child: Text('添加到歌单')),
            ],
          ),
        ],
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.player,
    required this.dragValue,
    required this.onDrag,
    required this.onDragEnd,
    this.compact = false,
  });

  final PlayerController player;
  final double? dragValue;
  final ValueChanged<double> onDrag;
  final ValueChanged<double> onDragEnd;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final total = player.duration.inMilliseconds;
    final value = dragValue ?? (total <= 0 ? 0.0 : (player.position.inMilliseconds / total).clamp(0.0, 1.0).toDouble());
    final shown = Duration(milliseconds: (value * total).round());
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 2,
            activeTrackColor: Colors.white70,
            inactiveTrackColor: Colors.white.withValues(alpha: 0.16),
            thumbColor: Colors.white,
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4.5),
          ),
          child: Slider(
            value: value,
            onChanged: total <= 0 ? null : onDrag,
            onChangeEnd: total <= 0 ? null : onDragEnd,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(formatDuration(shown), style: const TextStyle(color: Colors.white38, fontSize: 10.5)),
              Text(formatDuration(player.duration), style: const TextStyle(color: Colors.white38, fontSize: 10.5)),
            ],
          ),
        ),
      ],
    );
  }
}

class _TransportControls extends StatelessWidget {
  const _TransportControls({required this.player, this.compact = false});

  final PlayerController player;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: '随机播放',
          onPressed: player.toggleShuffle,
          icon: Icon(Icons.shuffle_rounded, size: 19, color: player.shuffle ? Colors.white : Colors.white38),
        ),
        const SizedBox(width: 2),
        IconButton(
          tooltip: '上一首',
          onPressed: player.previous,
          icon: const Icon(Icons.skip_previous_rounded, size: 32, color: Colors.white),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: player.playing ? '暂停' : '播放',
          onPressed: player.togglePlay,
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            fixedSize: Size(compact ? 56 : 62, compact ? 56 : 62),
          ),
          icon: Icon(player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: compact ? 30 : 34),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: '下一首',
          onPressed: player.next,
          icon: const Icon(Icons.skip_next_rounded, size: 32, color: Colors.white),
        ),
        const SizedBox(width: 2),
        IconButton(
          tooltip: '循环模式',
          onPressed: player.cycleRepeat,
          icon: Icon(
            player.repeat == RepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
            size: 19,
            color: player.repeat == RepeatMode.off ? Colors.white38 : Colors.white,
          ),
        ),
      ],
    );
  }
}

class _LyricsPanel extends StatefulWidget {
  const _LyricsPanel({
    super.key,
    required this.lyrics,
    required this.loading,
    required this.position,
    this.onRetry,
    this.fullScreen = false,
  });

  final Lyrics? lyrics;
  final bool loading;
  final Duration position;
  final VoidCallback? onRetry;
  final bool fullScreen;

  @override
  State<_LyricsPanel> createState() => _LyricsPanelState();
}

class _LyricsPanelState extends State<_LyricsPanel> {
  final ItemScrollController _itemScroll = ItemScrollController();
  int _active = -1;

  @override
  void didUpdateWidget(covariant _LyricsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.lyrics, widget.lyrics)) _active = -1;
  }

  int _indexAt(Lyrics lyrics) {
    if (!lyrics.synced) return -1;
    var index = -1;
    for (var i = 0; i < lyrics.lines.length; i++) {
      final time = lyrics.lines[i].time;
      if (time == null) continue;
      if (time <= widget.position) {
        index = i;
      } else {
        break;
      }
    }
    return index;
  }

  void _scrollTo(int index) {
    if (index < 0 || !_itemScroll.isAttached) return;
    _itemScroll.scrollTo(
      index: index,
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeOutCubic,
      alignment: 0.44,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lyrics = widget.lyrics;
    if (widget.loading) {
      return const Center(
        child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54)),
      );
    }
    if (lyrics == null || lyrics.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lyrics_outlined, color: Colors.white38, size: 30),
            const SizedBox(height: 12),
            const Text('暂无歌词', style: TextStyle(color: Colors.white70, fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text(
              '已尝试逐行歌词、LRCLIB、网易云与 lyrics.ovh',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 11.5),
            ),
            if (widget.onRetry != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: widget.onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 16, color: Colors.white70),
                label: const Text('重新获取', style: TextStyle(color: Colors.white70)),
              ),
            ],
          ],
        ),
      );
    }

    if (!lyrics.synced) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
        child: Text(
          lyrics.plainText,
          textAlign: widget.fullScreen ? TextAlign.center : TextAlign.left,
          style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.9),
        ),
      );
    }

    final active = _indexAt(lyrics);
    if (active != _active) {
      _active = active;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollTo(active);
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Text('歌词 · ${lyrics.provider}', style: const TextStyle(color: Colors.white30, fontSize: 10.5, letterSpacing: 0.5)),
        ),
        Expanded(
          child: ScrollablePositionedList.builder(
            itemScrollController: _itemScroll,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            itemCount: lyrics.lines.length,
            itemBuilder: (context, index) {
              final line = lyrics.lines[index];
              final isActive = index == active;
              final isPast = active >= 0 && index < active;
              final textColor = isActive
                  ? Colors.white
                  : isPast
                      ? Colors.white.withValues(alpha: 0.28)
                      : Colors.white.withValues(alpha: 0.42);
              return GestureDetector(
                onTap: line.time == null ? null : () => context.read<PlayerController>().seek(line.time!),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: isActive ? 12 : 9, horizontal: 4),
                  child: Column(
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOut,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: textColor,
                          fontSize: isActive ? (widget.fullScreen ? 23 : 20) : (widget.fullScreen ? 16 : 15),
                          fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                          height: 1.35,
                        ),
                        child: Text(line.text, textAlign: TextAlign.center),
                      ),
                      if (line.translation?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 5),
                        Text(
                          line.translation!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: isActive ? 0.58 : 0.24),
                            fontSize: isActive ? 12.5 : 11,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

void showQueueSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFF181917),
    builder: (_) => const _QueueSheet(),
  );
}

class _QueueSheet extends StatelessWidget {
  const _QueueSheet();

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerController>();
    final queue = player.queue;
    final height = MediaQuery.sizeOf(context).height * 0.72;
    return SizedBox(
      height: height,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Row(
              children: [
                const Text('播放队列', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(width: 8),
                Text('${queue.length} 首', style: const TextStyle(fontSize: 12, color: Colors.white38)),
                const Spacer(),
                if (queue.isNotEmpty)
                  TextButton.icon(
                    onPressed: player.clearQueue,
                    icon: const Icon(Icons.delete_sweep_rounded, size: 17, color: Colors.white54),
                    label: const Text('清空', style: TextStyle(color: Colors.white54)),
                  ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20, color: Colors.white54),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
          Expanded(
            child: queue.isEmpty
                ? const Center(child: Text('队列是空的', style: TextStyle(color: Colors.white38)))
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: queue.length,
                    onReorder: player.reorderQueue,
                    itemBuilder: (context, index) {
                      final track = queue[index];
                      final isCurrent = player.currentIndex == index;
                      return Material(
                        key: ValueKey('${track.id}-$index'),
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => player.playQueue(queue, index: index),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 24,
                                  child: isCurrent
                                      ? const Icon(Icons.graphic_eq_rounded, size: 17, color: Colors.white70)
                                      : ReorderableDragStartListener(
                                          index: index,
                                          child: const Icon(Icons.drag_handle_rounded, size: 17, color: Colors.white24),
                                        ),
                                ),
                                const SizedBox(width: 4),
                                CoverArt(url: track.coverUrl, size: 38, radius: 8),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: isCurrent ? Colors.white : Colors.white70),
                                      ),
                                      Text(
                                        track.displayArtist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11.5, color: Colors.white38),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: '从队列移除',
                                  onPressed: () => player.removeFromQueue(index),
                                  icon: const Icon(Icons.close_rounded, size: 17, color: Colors.white38),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
