import 'dart:math';

import 'package:material_ui/material_ui.dart' hide RepeatMode;
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/core/utils/format.dart';
import 'package:rill/data/models/lyrics.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/state/player_controller.dart';

void openPlayer(BuildContext context) {
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      pageBuilder: (_, animation, __) => const PlayerScreen(),
      transitionsBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.06),
            end: Offset.zero,
          ).animate(curved),
          child: FadeTransition(opacity: curved, child: child),
        );
      },
      transitionDuration: const Duration(milliseconds: 260),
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

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final player = context.watch<PlayerController>();
    final current = player.current;

    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _PlayerHeader(player: player),
            Expanded(
              child: current == null
                  ? const EmptyState(
                      icon: Icons.music_note_rounded,
                      title: '还没有正在播放的歌曲',
                      description: '从曲库或在线音乐里挑一首开始吧。',
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 900;
                        if (wide) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(48, 12, 48, 36),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                  width: 380,
                                  child: _PlayerLeft(
                                    player: player,
                                    dragValue: _dragValue,
                                    onDragChanged: (value) =>
                                        setState(() => _dragValue = value),
                                    onDragEnd: (value) {
                                      player.seek(
                                        Duration(
                                          milliseconds:
                                              (value * player.duration.inMilliseconds)
                                                  .round(),
                                        ),
                                      );
                                      setState(() => _dragValue = null);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 56),
                                Expanded(
                                  child: LyricsPane(
                                    lyrics: player.lyrics,
                                    loading: player.lyricsLoading,
                                    position: player.position,
                                    onRetry: player.reloadLyrics,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return _MobilePlayer(
                          player: player,
                          dragValue: _dragValue,
                          onDragChanged: (value) =>
                              setState(() => _dragValue = value),
                          onDragEnd: (value) {
                            player.seek(
                              Duration(
                                milliseconds:
                                    (value * player.duration.inMilliseconds)
                                        .round(),
                              ),
                            );
                            setState(() => _dragValue = null);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerHeader extends StatelessWidget {
  const _PlayerHeader({required this.player});

  final PlayerController player;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: '收起',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  '正在播放',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  player.current?.provider ?? '溪音 Rill',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: colors.muted),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '播放队列',
            onPressed: () => showQueueSheet(context),
            icon: const Icon(Icons.queue_music_rounded),
          ),
        ],
      ),
    );
  }
}

class _PlayerLeft extends StatelessWidget {
  const _PlayerLeft({
    required this.player,
    required this.dragValue,
    required this.onDragChanged,
    required this.onDragEnd,
  });

  final PlayerController player;
  final double? dragValue;
  final ValueChanged<double> onDragChanged;
  final ValueChanged<double> onDragEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final track = player.current!;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: colors.ink.withValues(alpha: 0.08),
                    blurRadius: 38,
                    offset: const Offset(0, 18),
                  ),
                ],
              ),
              child: CoverArt(
                filePath: track.coverPath,
                url: track.coverUrl,
                radius: 22,
                icon: Icons.graphic_eq_rounded,
              ),
            ),
          ),
        ),
        const SizedBox(height: 30),
        Text(
          track.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          track.displayArtist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 14, color: colors.muted),
        ),
        const SizedBox(height: 26),
        _ProgressBar(
          player: player,
          dragValue: dragValue,
          onChanged: onDragChanged,
          onEnd: onDragEnd,
        ),
        const SizedBox(height: 12),
        _TransportControls(player: player),
        const SizedBox(height: 20),
        _VolumeBar(player: player),
        if (player.error != null) ...[
          const SizedBox(height: 10),
          Text(
            player.error!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: colors.danger),
          ),
        ],
      ],
    );
  }
}

class _MobilePlayer extends StatelessWidget {
  const _MobilePlayer({
    required this.player,
    required this.dragValue,
    required this.onDragChanged,
    required this.onDragEnd,
  });

  final PlayerController player;
  final double? dragValue;
  final ValueChanged<double> onDragChanged;
  final ValueChanged<double> onDragEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final track = player.current!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final coverSize = min(
          constraints.maxWidth * 0.58,
          constraints.maxHeight * 0.32,
        ).clamp(140.0, 280.0).toDouble();
        return Column(
          children: [
            const SizedBox(height: 10),
            CoverArt(
              filePath: track.coverPath,
              url: track.coverUrl,
              size: coverSize,
              radius: 20,
              icon: Icons.graphic_eq_rounded,
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    track.displayArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: colors.muted),
                  ),
                  const SizedBox(height: 12),
                  _ProgressBar(
                    player: player,
                    dragValue: dragValue,
                    onChanged: onDragChanged,
                    onEnd: onDragEnd,
                    compact: true,
                  ),
                  _TransportControls(player: player, compact: true),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 12),
                child: LyricsPane(
                  lyrics: player.lyrics,
                  loading: player.lyricsLoading,
                  position: player.position,
                  onRetry: player.reloadLyrics,
                  compact: true,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.player,
    required this.dragValue,
    required this.onChanged,
    required this.onEnd,
    this.compact = false,
  });

  final PlayerController player;
  final double? dragValue;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onEnd;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final total = player.duration.inMilliseconds;
    final shownMs = dragValue == null
        ? player.position.inMilliseconds
        : (dragValue! * total).round();
    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: compact ? 2 : 3,
            thumbShape: RoundSliderThumbShape(
              enabledThumbRadius: compact ? 5 : 6,
            ),
          ),
          child: Slider(
            value: dragValue ??
                (total <= 0
                    ? 0
                    : (player.position.inMilliseconds / total).clamp(0.0, 1.0).toDouble()),
            onChanged: total <= 0 ? null : onChanged,
            onChangeEnd: total <= 0 ? null : onEnd,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDuration(Duration(milliseconds: shownMs)),
                style: TextStyle(fontSize: 11, color: colors.muted),
              ),
              Text(
                formatDuration(player.duration),
                style: TextStyle(fontSize: 11, color: colors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TransportControls extends StatelessWidget {
  const _TransportControls({
    required this.player,
    this.compact = false,
  });

  final PlayerController player;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final iconSize = compact ? 24.0 : 26.0;
    final playSize = compact ? 58.0 : 64.0;
    final repeatIcon = player.repeat == RepeatMode.one
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: '随机播放',
          onPressed: player.toggleShuffle,
          color: player.shuffle ? colors.accent : colors.muted,
          icon: Icon(Icons.shuffle_rounded, size: compact ? 20 : 22),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: '上一首',
          onPressed: player.previous,
          icon: Icon(Icons.skip_previous_rounded, size: iconSize + 4),
        ),
        const SizedBox(width: 10),
        IconButton.filled(
          tooltip: player.playing ? '暂停' : '播放',
          onPressed: player.togglePlay,
          style: IconButton.styleFrom(
            backgroundColor: colors.accent,
            foregroundColor: colors.onAccent,
            fixedSize: Size(playSize, playSize),
          ),
          icon: Icon(
            player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: compact ? 30 : 34,
          ),
        ),
        const SizedBox(width: 10),
        IconButton(
          tooltip: '下一首',
          onPressed: player.next,
          icon: Icon(Icons.skip_next_rounded, size: iconSize + 4),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: '循环模式',
          onPressed: player.cycleRepeat,
          color: player.repeat == RepeatMode.off ? colors.muted : colors.accent,
          icon: Icon(repeatIcon, size: compact ? 20 : 22),
        ),
      ],
    );
  }
}

class _VolumeBar extends StatelessWidget {
  const _VolumeBar({required this.player});

  final PlayerController player;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Row(
      children: [
        IconButton(
          tooltip: player.volume > 0 ? '静音' : '取消静音',
          onPressed: player.toggleMute,
          icon: Icon(
            player.volume > 0
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded,
            size: 20,
            color: colors.muted,
          ),
        ),
        Expanded(
          child: Slider(
            value: player.volume,
            onChanged: player.setVolume,
          ),
        ),
        SizedBox(
          width: 34,
          child: Text(
            '${(player.volume * 100).round()}',
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 11, color: colors.muted),
          ),
        ),
      ],
    );
  }
}

class LyricsPane extends StatefulWidget {
  const LyricsPane({
    super.key,
    required this.lyrics,
    required this.loading,
    required this.position,
    this.onRetry,
    this.compact = false,
  });

  final Lyrics? lyrics;
  final bool loading;
  final Duration position;
  final VoidCallback? onRetry;
  final bool compact;

  @override
  State<LyricsPane> createState() => _LyricsPaneState();
}

class _LyricsPaneState extends State<LyricsPane> {
  final ScrollController _controller = ScrollController();
  int _activeIndex = -1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _indexForPosition(Lyrics lyrics) {
    if (!lyrics.synced) return -1;
    var index = -1;
    for (var i = 0; i < lyrics.lines.length; i++) {
      final time = lyrics.lines[i].time;
      if (time != null && time <= widget.position) {
        index = i;
      } else if (time != null) {
        break;
      }
    }
    return index;
  }

  void _scrollToActive(int index) {
    if (!_controller.hasClients || index < 0) return;
    final target = (index * 64.0 - 110).clamp(
      0.0,
      _controller.position.maxScrollExtent,
    ).toDouble();
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final lyrics = widget.lyrics;

    if (widget.loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(height: 12),
            Text(
              '正在寻找歌词…',
              style: TextStyle(fontSize: 12, color: colors.muted),
            ),
          ],
        ),
      );
    }

    if (lyrics == null || lyrics.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lyrics_outlined, color: colors.muted, size: 28),
            const SizedBox(height: 10),
            Text('暂无歌词', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              '已尝试本地 LRC、标签、LRCLIB、网易云与 lyrics.ovh',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: colors.muted),
            ),
            if (widget.onRetry != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: widget.onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('重新获取'),
              ),
            ],
          ],
        ),
      );
    }

    if (!lyrics.synced) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LyricsLabel(provider: lyrics.provider),
          const SizedBox(height: 10),
          Expanded(
            child: SingleChildScrollView(
              controller: _controller,
              child: Text(
                lyrics.plainText,
                style: TextStyle(
                  fontSize: widget.compact ? 13.5 : 15,
                  height: 1.9,
                  color: colors.ink.withValues(alpha: 0.85),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final active = _indexForPosition(lyrics);
    if (active != _activeIndex) {
      _activeIndex = active;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToActive(active);
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LyricsLabel(provider: lyrics.provider),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.builder(
            controller: _controller,
            itemExtent: 64,
            padding: const EdgeInsets.only(top: 60, bottom: 60),
            itemCount: lyrics.lines.length,
            itemBuilder: (context, index) {
              final line = lyrics.lines[index];
              final isActive = index == active;
              return GestureDetector(
                onTap: line.time == null
                    ? null
                    : () {
                        context
                            .read<PlayerController>()
                            .seek(line.time!);
                      },
                behavior: HitTestBehavior.opaque,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 220),
                    style: TextStyle(
                      fontSize: isActive
                          ? (widget.compact ? 16 : 19)
                          : (widget.compact ? 14 : 16),
                      height: 1.35,
                      fontWeight:
                          isActive ? FontWeight.w600 : FontWeight.w400,
                      color: isActive
                          ? colors.accent
                          : colors.muted.withValues(alpha: 0.72),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(line.text),
                        if (line.translation != null &&
                            line.translation!.trim().isNotEmpty)
                          Text(
                            line.translation!,
                            style: TextStyle(
                              fontSize: isActive ? 12 : 11,
                              height: 1.4,
                              color: colors.muted.withValues(
                                alpha: isActive ? 0.9 : 0.55,
                              ),
                            ),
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
    );
  }
}

class _LyricsLabel extends StatelessWidget {
  const _LyricsLabel({required this.provider});

  final String provider;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Text(
      '歌词 · $provider',
      style: TextStyle(
        fontSize: 11,
        letterSpacing: 0.4,
        color: colors.muted,
      ),
    );
  }
}

void showQueueSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _QueueSheet(),
  );
}

class _QueueSheet extends StatelessWidget {
  const _QueueSheet();

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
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
                Text('播放队列', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(width: 8),
                Text(
                  '${queue.length} 首',
                  style: TextStyle(fontSize: 12, color: colors.muted),
                ),
                const Spacer(),
                if (queue.isNotEmpty)
                  TextButton.icon(
                    onPressed: player.clearQueue,
                    icon: const Icon(Icons.delete_sweep_rounded, size: 17),
                    label: const Text('清空'),
                  ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: queue.isEmpty
                ? const EmptyState(
                    icon: Icons.queue_music_rounded,
                    title: '队列是空的',
                    description: '播放歌曲后，队列会出现在这里。',
                  )
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 24,
                                  child: isCurrent
                                      ? Icon(
                                          Icons.graphic_eq_rounded,
                                          size: 17,
                                          color: colors.accent,
                                        )
                                      : ReorderableDragStartListener(
                                          index: index,
                                          child: Icon(
                                            Icons.drag_handle_rounded,
                                            size: 17,
                                            color: colors.muted,
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 4),
                                CoverArt(
                                  filePath: track.coverPath,
                                  url: track.coverUrl,
                                  size: 38,
                                  radius: 8,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: isCurrent
                                              ? colors.accent
                                              : colors.ink,
                                        ),
                                      ),
                                      Text(
                                        track.displayArtist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: colors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: '从队列移除',
                                  onPressed: () => player.removeFromQueue(index),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 17,
                                    color: colors.muted,
                                  ),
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
