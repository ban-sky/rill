import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/app_theme.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/core/utils/format.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/data/remote/remote_media.dart';
import 'package:rill/data/services/artwork_service.dart';
import 'package:rill/data/services/download_service.dart';
import 'package:rill/features/player/player_screen.dart';
import 'package:rill/state/player_controller.dart';

/// Square artwork with a quiet gradient placeholder.
class CoverArt extends StatefulWidget {
  const CoverArt({
    super.key,
    this.url,
    this.size,
    this.radius = 12,
    this.icon = Icons.graphic_eq_rounded,
    this.artist,
    this.album,
    this.title,
    this.artistImage = false,
  });

  final String? url;
  final double? size;
  final double radius;
  final IconData icon;
  final String? artist;
  final String? album;
  final String? title;
  final bool artistImage;

  @override
  State<CoverArt> createState() => _CoverArtState();
}

class _CoverArtState extends State<CoverArt> {
  Future<String?>? _fallback;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepareFallback();
  }

  @override
  void didUpdateWidget(covariant CoverArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.artist != widget.artist ||
        oldWidget.album != widget.album ||
        oldWidget.title != widget.title ||
        oldWidget.artistImage != widget.artistImage) {
      _fallback = null;
      _prepareFallback();
    }
  }

  void _prepareFallback() {
    if (_fallback != null) return;
    if (widget.url != null && widget.url!.isNotEmpty) return;
    if ((widget.artist ?? '').isEmpty) return;
    final service = context.read<ArtworkService>();
    _fallback = widget.artistImage
        ? service.artistImage(widget.artist)
        : service.albumCover(
            artist: widget.artist,
            album: widget.album,
            title: widget.title,
          );
  }

  @override
  Widget build(BuildContext context) {
    if (_fallback == null) return _buildImage(context, widget.url);
    return FutureBuilder<String?>(
      future: _fallback,
      builder: (context, snapshot) {
        final url = (widget.url != null && widget.url!.isNotEmpty)
            ? widget.url
            : snapshot.data;
        return _buildImage(context, url);
      },
    );
  }

  Widget _buildImage(BuildContext context, String? url) {
    final colors = context.rill;
    Widget image;
    if (url != null && url.isNotEmpty) {
      image = Image.network(
        url,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => _placeholder(colors),
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : _placeholder(colors),
      );
    } else {
      image = _placeholder(colors);
    }

    final clipped = ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: image,
    );
    if (widget.size == null) {
      return AspectRatio(aspectRatio: 1, child: clipped);
    }
    return SizedBox(width: widget.size, height: widget.size, child: clipped);
  }

  Widget _placeholder(RillColors colors) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.surfaceAlt, colors.surface],
        ),
      ),
      child: Center(
        child: Icon(
          widget.icon,
          color: colors.muted.withValues(alpha: 0.5),
          size: (widget.size ?? 120) * 0.28,
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.only(bottom: RillSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 12.5, color: colors.muted),
                  ),
                ],
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 13, color: colors.muted),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon, color: colors.muted, size: 25),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (description != null) ...[
              const SizedBox(height: 7),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Text(
                  description!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: colors.muted,
                  ),
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 20),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class AlbumCard extends StatelessWidget {
  const AlbumCard({
    super.key,
    required this.album,
    required this.onTap,
    this.starred = false,
    this.onToggleStar,
  });

  final RemoteAlbum album;
  final VoidCallback onTap;
  final bool starred;
  final VoidCallback? onToggleStar;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              CoverArt(
                url: album.coverUrl,
                artist: album.artist,
                album: album.name,
                radius: 16,
                icon: Icons.album_rounded,
              ),
              if (onToggleStar != null)
                Positioned(
                  top: 8,
                  right: 8,
                  child: _HeartButton(
                    starred: starred,
                    onPressed: onToggleStar!,
                    filledBackground: true,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            album.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
          const SizedBox(height: 2),
          Text(
            album.year == null
                ? album.artist
                : '${album.artist} · ${album.year}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

class ArtistCard extends StatelessWidget {
  const ArtistCard({
    super.key,
    required this.artist,
    required this.onTap,
  });

  final RemoteArtist artist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        children: [
          CoverArt(
            url: artist.coverUrl,
            artist: artist.name,
            artistImage: true,
            radius: 999,
            icon: Icons.person_rounded,
          ),
          const SizedBox(height: 9),
          Text(
            artist.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Text(
            '${artist.albumCount} 张专辑',
            style: TextStyle(fontSize: 11.5, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

class ArtistChip extends StatelessWidget {
  const ArtistChip({
    super.key,
    required this.artist,
    required this.onTap,
  });

  final RemoteArtist artist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CoverArt(
              url: artist.coverUrl,
              artist: artist.name,
              artistImage: true,
              size: 32,
              radius: 999,
              icon: Icons.person_rounded,
            ),
            const SizedBox(width: 9),
            Text(
              artist.name,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
            ),
            const SizedBox(width: 6),
            Text(
              '${artist.albumCount}',
              style: TextStyle(fontSize: 11.5, color: colors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class PlaylistCard extends StatelessWidget {
  const PlaylistCard({
    super.key,
    required this.playlist,
    required this.onTap,
  });

  final RemotePlaylist playlist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CoverArt(
            url: playlist.coverUrl,
            radius: 16,
            icon: Icons.queue_music_rounded,
          ),
          const SizedBox(height: 10),
          Text(
            playlist.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
          const SizedBox(height: 2),
          Text(
            '${playlist.songCount} 首歌曲',
            style: TextStyle(fontSize: 12, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

class SongRow extends StatelessWidget {
  const SongRow({
    super.key,
    required this.track,
    this.onPlay,
    this.showAlbum = true,
    this.showCover = true,
    this.leading,
    this.trailing,
    this.starred = false,
    this.onToggleStar,
    this.onAddToPlaylist,
    this.onRemoveFromPlaylist,
    this.onOpenPlayer,
  });

  final Track track;
  final VoidCallback? onPlay;
  final bool showAlbum;
  final bool showCover;
  final Widget? leading;
  final Widget? trailing;
  final bool starred;
  final VoidCallback? onToggleStar;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onRemoveFromPlaylist;
  final VoidCallback? onOpenPlayer;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final isCurrent = context.select<PlayerController, bool>(
      (player) => player.current?.id == track.id,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: isCurrent
            ? colors.accentSoft.withValues(alpha: 0.45)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onPlay ?? () => context.read<PlayerController>().playTrack(track),
          borderRadius: BorderRadius.circular(14),
          hoverColor: colors.surfaceAlt.withValues(alpha: 0.7),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                if (leading != null) ...[
                  SizedBox(width: 28, child: leading),
                  const SizedBox(width: 8),
                ] else if (showCover) ...[
                  _SongCover(track: track, onPlay: onPlay),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (isCurrent) ...[
                            Icon(
                              Icons.graphic_eq_rounded,
                              size: 15,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: isCurrent ? colors.accent : colors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        showAlbum
                            ? '${track.displayArtist} · ${track.displayAlbum}'
                            : track.displayArtist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: colors.muted),
                      ),
                    ],
                  ),
                ),
                if (track.isPreview) _PreviewTag(),
                if (trailing != null)
                  trailing!
                else ...[
                  if (onToggleStar != null)
                    _HeartButton(
                      starred: starred,
                      onPressed: onToggleStar!,
                    ),
                  Text(
                    formatDuration(track.duration),
                    style: TextStyle(fontSize: 12, color: colors.muted),
                  ),
                  _SongMenu(
                    track: track,
                    onAddToPlaylist: onAddToPlaylist,
                    onRemoveFromPlaylist: onRemoveFromPlaylist,
                    onOpenPlayer: onOpenPlayer,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SongCover extends StatelessWidget {
  const _SongCover({required this.track, this.onPlay});

  final Track track;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        final player = context.read<PlayerController>();
        if (player.current?.id != track.id) {
          if (onPlay != null) {
            onPlay!();
          } else {
            player.playTrack(track);
          }
        }
        openPlayer(context, lyrics: true);
      },
      child: CoverArt(
        url: track.coverUrl,
        artist: track.displayArtist,
        album: track.displayAlbum,
        title: track.title,
        size: 56,
        radius: 12,
      ),
    );
  }
}

class _HeartButton extends StatelessWidget {
  const _HeartButton({
    required this.starred,
    required this.onPressed,
    this.filledBackground = false,
  });

  final bool starred;
  final VoidCallback onPressed;
  final bool filledBackground;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final icon = Icon(
      starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      size: 16,
      color: starred ? colors.accent : colors.muted,
    );
    if (filledBackground) {
      return Material(
        color: const Color(0x73000000),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(width: 34, height: 34, child: icon),
        ),
      );
    }
    return IconButton(
      tooltip: starred ? '取消喜欢' : '喜欢',
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      icon: icon,
    );
  }
}

class _PreviewTag extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '试听',
        style: TextStyle(fontSize: 10, color: colors.muted),
      ),
    );
  }
}

class _SongMenu extends StatelessWidget {
  const _SongMenu({
    required this.track,
    this.onAddToPlaylist,
    this.onRemoveFromPlaylist,
    this.onOpenPlayer,
  });

  final Track track;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onRemoveFromPlaylist;
  final VoidCallback? onOpenPlayer;

  @override
  Widget build(BuildContext context) {
    final downloads = context.watch<DownloadService>();
    final canDownload = (track.streamUrl?.isNotEmpty ?? false) && !downloads.isDownloaded(track.id);
    final downloading = downloads.isDownloading(track.id);
    return PopupMenuButton<String>(
      tooltip: '更多',
      icon: const Icon(Icons.more_horiz_rounded, size: 20),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 172),
      onSelected: (value) async {
        final player = context.read<PlayerController>();
        switch (value) {
          case 'next':
            player.addToQueue(track, playNext: true);
          case 'queue':
            player.addToQueue(track);
          case 'playlist':
            onAddToPlaylist?.call();
          case 'remove':
            onRemoveFromPlaylist?.call();
          case 'download':
            try {
              await context.read<DownloadService>().download(track);
              if (context.mounted) showRillSnack(context, '已下载 ${track.title}');
            } catch (error) {
              if (context.mounted) showRillSnack(context, '$error');
            }
          case 'player':
            (onOpenPlayer ?? () => openPlayer(context)).call();
        }
      },
      itemBuilder: (context) => [
        if (canDownload)
          const PopupMenuItem(
            value: 'download',
            child: _MenuLine(icon: Icons.download_rounded, text: '下载歌曲'),
          ),
        if (downloading)
          const PopupMenuItem(
            enabled: false,
            child: _MenuLine(icon: Icons.downloading_rounded, text: '正在下载'),
          ),
        const PopupMenuItem(
          value: 'next',
          child: _MenuLine(icon: Icons.playlist_play_rounded, text: '下一首播放'),
        ),
        const PopupMenuItem(
          value: 'queue',
          child: _MenuLine(icon: Icons.queue_music_rounded, text: '加入播放队列'),
        ),
        if (onAddToPlaylist != null)
          const PopupMenuItem(
            value: 'playlist',
            child: _MenuLine(
              icon: Icons.playlist_add_rounded,
              text: '添加到歌单',
            ),
          ),
        if (onRemoveFromPlaylist != null)
          const PopupMenuItem(
            value: 'remove',
            child: _MenuLine(
              icon: Icons.playlist_remove_rounded,
              text: '从歌单移除',
            ),
          ),
        const PopupMenuItem(
          value: 'player',
          child: _MenuLine(icon: Icons.lyrics_outlined, text: '打开播放页'),
        ),
      ],
    );
  }
}

class _MenuLine extends StatelessWidget {
  const _MenuLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 10),
        Text(text),
      ],
    );
  }
}

void showRillSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
