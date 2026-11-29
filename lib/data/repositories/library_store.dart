import 'dart:convert';
import 'dart:io';

import 'package:rill/data/models/track.dart';

class LibrarySnapshot {
  const LibrarySnapshot({
    required this.tracks,
    required this.savedAtMs,
  });

  final List<Track> tracks;
  final int savedAtMs;
}

class LibraryStore {
  LibraryStore(this.directory);

  final Directory directory;

  File get _file => File('${directory.path}${Platform.pathSeparator}library.json');

  Future<LibrarySnapshot?> load() async {
    try {
      final file = _file;
      if (!await file.exists()) return null;
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map<String, dynamic>) return null;
      final songs = raw['songs'];
      if (songs is! List) return null;
      final tracks = songs
          .whereType<Map>()
          .map((item) => Track.fromJson(item.cast<String, dynamic>()))
          .where((track) => track.hasLocalFile)
          .toList(growable: false);
      return LibrarySnapshot(
        tracks: tracks,
        savedAtMs: (raw['savedAt'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(List<Track> tracks) async {
    await directory.create(recursive: true);
    final temp = File('${_file.path}.tmp');
    final payload = jsonEncode(<String, dynamic>{
      'version': 1,
      'savedAt': DateTime.now().millisecondsSinceEpoch,
      'songs': tracks.map((track) => track.toJson()).toList(growable: false),
    });
    await temp.writeAsString(payload, flush: true);
    if (await _file.exists()) await _file.delete();
    await temp.rename(_file.path);
  }

  Future<void> clear() async {
    final file = _file;
    if (await file.exists()) await file.delete();
  }
}
