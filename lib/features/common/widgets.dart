import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/app_theme.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/core/utils/format.dart';
import 'package:rill/data/models/album.dart';
import 'package:rill/data/models/artist.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/features/player/player_screen.dart';
import 'package:rill/state/player_controller.dart';

/// Square artwork with a quiet paper placeholder. Local covers win over remote
/// artwork, and a broken file simply falls back to the placeholder.
class CoverArt extends StatelessWidget {
  const CoverArt({
    super.key,
    this.filePath,
    this.url,
    this.size,
    this.radius = 12,
    this.icon = Icons.graphic_eq_rounded,
  });

  final String? filePath;
  final String? url;
  final double? size;
  final double radius;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    Widget image;
    if (filePath != null && filePath!.isNotEmpty) {
      image = Image.file(
        File(filePath!),
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => _placeholder(colors),
      );
    } else if (url != null && url!.isNotEmpty) {
      image = Image.network(
        url!,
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
      borderRadius: BorderRadius.circular(radius),
      child: image,
    );
    if (size == null) {
      return AspectRatio(aspectRatio: 1, child: clipped);
    }
    return SizedBox(width: size, height: size, child: clipped);
  }

  Widget _placeholder(RillColors colors) {
    return ColoredBox(
      color: colors.surfaceAlt,
      child: Center(
        child: Icon(
          icon,
          color: colors.muted.withValues(alpha: 0.55),
          size: (size ?? 120) * 0.3,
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
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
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
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: BorderRadius.circular(18),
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
              const SizedBox(height: 6),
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

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: 20,
                ),
          ),
          const SizedBox(height: 3),
          Text(label, style: TextStyle(fontSize: 12, color: colors.muted)),
        ],
      ),
    );
  }
}

class AlbumCard extends StatelessWidget {
  const AlbumCard({
    super.key,
    required this.album,
    required this.onTap,
  });

  final Album album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CoverArt(
            filePath: album.coverPath,
            url: album.coverUrl,
            radius: 14,
            icon: Icons.album_rounded,
          ),
          const SizedBox(height: 9),
          Text(
            album.displayTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
          const SizedBox(height: 2),
          Text(
            album.displayArtist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: colors.muted),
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

  final Artist artist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CoverArt(
              filePath: artist.coverPath,
              size: 30,
              radius: 999,
              icon: Icons.person_rounded,
            ),
            const SizedBox(width: 9),
            Text(
              artist.displayName,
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
  });

  final Track track;
  final VoidCallback? onPlay;
  final bool showAlbum;
  final bool showCover;
  final Widget? leading;
  final Widget? trailing;
  final bool starred;
  final VoidCallback? onToggleStar;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final isCurrent = context.select<PlayerController, bool>(
      (player) => player.current?.id == track.id,
    );

    return InkWell(
      onTap: onPlay ?? () => context.read<PlayerController>().playTrack(track),
      borderRadius: BorderRadius.circular(10),
      hoverColor: colors.surfaceAlt.withValues(alpha: 0.7),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          children: [
            if (leading != null) ...[
              SizedBox(width: 26, child: leading),
              const SizedBox(width: 4),
            ] else if (showCover) ...[
              CoverArt(
                filePath: track.coverPath,
                url: track.coverUrl,
                size: 44,
                radius: 9,
              ),
              const SizedBox(width: 13),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: isCurrent ? colors.accent : colors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    showAlbum
                        ? '${track.displayArtist} · ${track.displayAlbum}'
                        : track.displayArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.8, color: colors.muted),
                  ),
                ],
              ),
            ),
            if (track.isPreview)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _PreviewTag(),
              ),
            if (trailing != null)
              trailing!
            else ...[
              if (onToggleStar != null)
                IconButton(
                  tooltip: starred ? '取消喜欢' : '喜欢',
                  onPressed: onToggleStar,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  icon: Icon(
                    starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    size: 16,
                    color: starred ? colors.accent : colors.muted,
                  ),
                ),
              Text(
                formatDuration(track.duration),
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
              const SizedBox(width: 2),
              _SongMenu(track: track),
            ],
          ],
        ),
      ),
    );
  }
}

class _PreviewTag extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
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
  const _SongMenu({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: '更多',
      icon: Icon(Icons.more_horiz_rounded, size: 18),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 150),
      onSelected: (value) {
        final player = context.read<PlayerController>();
        switch (value) {
          case 'next':
            player.addToQueue(track, playNext: true);
          case 'queue':
            player.addToQueue(track);
          case 'player':
            openPlayer(context);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'next',
          child: Row(
            children: [
              Icon(Icons.playlist_play_rounded, size: 18),
              SizedBox(width: 10),
              Text('下一首播放'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'queue',
          child: Row(
            children: [
              Icon(Icons.queue_music_rounded, size: 18),
              SizedBox(width: 10),
              Text('加入播放队列'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'player',
          child: Row(
            children: [
              Icon(Icons.lyrics_outlined, size: 18),
              SizedBox(width: 10),
              Text('打开播放页'),
            ],
          ),
        ),
      ],
    );
  }
}

void showRillSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
