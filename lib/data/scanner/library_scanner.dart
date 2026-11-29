import 'dart:io';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:rill/core/utils/mime.dart';
import 'package:rill/data/models/ids.dart';
import 'package:rill/data/models/track.dart';

class ScanProgress {
  const ScanProgress({
    required this.processed,
    required this.total,
    required this.current,
  });

  final int processed;
  final int total;
  final String current;

  double get fraction => total == 0 ? 0 : processed / total;
}

class ScanResult {
  const ScanResult({
    required this.tracks,
    required this.errors,
    required this.cancelled,
  });

  final List<Track> tracks;
  final List<String> errors;
  final bool cancelled;
}

/// Walks the configured folders, reads tags with audio_metadata_reader and
/// stores embedded artwork in a content-addressed cover cache.
class LibraryScanner {
  LibraryScanner({required this.coversDirectory});

  final Directory coversDirectory;
  static const _skippedDirectories = <String>{
    '@eaDir',
    '#recycle',
    r'$RECYCLE.BIN',
    'System Volume Information',
    'node_modules',
  };

  Future<ScanResult> scan({
    required List<String> folders,
    Map<String, Track> previous = const <String, Track>{},
    void Function(ScanProgress progress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    await coversDirectory.create(recursive: true);
    final errors = <String>[];
    final files = <File>[];

    for (final folder in folders) {
      final dir = Directory(folder);
      if (!await dir.exists()) {
        errors.add('文件夹不存在：$folder');
        continue;
      }
      try {
        await for (final entity in dir.list(recursive: true, followLinks: false)) {
          if (isCancelled?.call() ?? false) {
            return ScanResult(tracks: const [], errors: errors, cancelled: true);
          }
          if (entity is! File) continue;
          final name = p.basename(entity.path);
          if (name.startsWith('.')) continue;
          final extension = extensionOf(entity.path);
          if (!audioExtensions.contains(extension)) continue;
          if (entity.path.split(Platform.pathSeparator).any(
                (segment) =>
                    _skippedDirectories.contains(segment) ||
                    (segment.startsWith('.') && segment.length > 1),
              )) {
            continue;
          }
          files.add(entity);
        }
      } catch (error) {
        errors.add('无法读取 $folder：$error');
      }
    }

    final unique = <String, File>{};
    for (final file in files) {
      unique[_key(file.path)] = file;
    }
    final list = unique.values.toList(growable: false);
    final tracks = <Track>[];
    final now = DateTime.now().millisecondsSinceEpoch;

    for (var index = 0; index < list.length; index++) {
      if (isCancelled?.call() ?? false) {
        return ScanResult(tracks: tracks, errors: errors, cancelled: true);
      }
      final file = list[index];
      final path = file.absolute.path;
      final cached = previous[_key(path)] ?? previous[path];
      try {
        final stat = await file.stat();
        if (cached != null &&
            cached.modifiedMs == stat.modified.millisecondsSinceEpoch &&
            cached.size == stat.size) {
          tracks.add(cached);
        } else {
          tracks.add(
            await _readTrack(
              file,
              path,
              stat,
              cached,
              addedAtMs: cached != null && cached.addedAtMs > 0
                  ? cached.addedAtMs
                  : now,
            ),
          );
        }
      } catch (error) {
        errors.add('${p.basename(path)}：$error');
      }
      onProgress?.call(
        ScanProgress(
          processed: index + 1,
          total: list.length,
          current: p.basename(path),
        ),
      );
      // Give the UI thread a chance to breathe on large libraries.
      if (index % 4 == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    return ScanResult(tracks: tracks, errors: errors, cancelled: false);
  }

  Future<Track> _readTrack(
    File file,
    String path,
    FileStat stat,
    Track? cached, {
    required int addedAtMs,
  }) async {
    AudioMetadata? metadata;
    try {
      metadata = readMetadata(file, getImage: true);
    } catch (_) {
      metadata = null;
    }

    final fallbackTitle = p.basenameWithoutExtension(path);
    final artist = _clean(metadata?.artist) ?? '未知艺人';
    final album = _clean(metadata?.album) ?? '未知专辑';
    final albumArtist = _clean(metadata?.albumArtist) ?? artist;
    final title = _clean(metadata?.title) ?? fallbackTitle;
    final coverPath = await _storeCover(metadata?.pictures);

    return Track(
      id: songIdForPath(path),
      path: path,
      title: title,
      artist: artist,
      album: album,
      albumArtist: albumArtist,
      duration: metadata?.duration ?? Duration.zero,
      trackNumber: metadata?.trackNumber ?? 0,
      discNumber: metadata?.discNumber ?? 0,
      year: metadata?.year?.year,
      genre: (metadata?.genres ?? const <String>[]).join(', '),
      embeddedLyrics: _clean(metadata?.lyrics),
      bitrate: metadata?.bitrate,
      sampleRate: metadata?.sampleRate,
      size: stat.size,
      modifiedMs: stat.modified.millisecondsSinceEpoch,
      addedAtMs: addedAtMs,
      coverPath: coverPath ?? cached?.coverPath,
      albumId: albumIdFor(album, albumArtist),
      artistId: artistIdFor(artist),
    );
  }

  Future<String?> _storeCover(List<Picture>? pictures) async {
    if (pictures == null || pictures.isEmpty) return null;
    final picture = pictures.firstWhere(
      (item) => item.pictureType == PictureType.coverFront,
      orElse: () => pictures.first,
    );
    if (picture.bytes.isEmpty) return null;
    final digest = sha1.convert(picture.bytes).toString();
    final extension = picture.mimetype.contains('png') ? 'png' : 'jpg';
    final file = File(
      '${coversDirectory.path}${Platform.pathSeparator}$digest.$extension',
    );
    if (!await file.exists()) {
      await file.writeAsBytes(picture.bytes, flush: true);
    }
    return file.path;
  }

  String? _clean(String? value) {
    final text = value?.trim();
    if (text == null || text.isEmpty) return null;
    return text;
  }

  String _key(String path) {
    final normalized = p.normalize(path);
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }
}
