import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rill/data/models/track.dart';

class DownloadedTrack {
  DownloadedTrack({
    required this.trackId,
    required this.path,
    required this.bytes,
    required this.title,
    required this.artist,
    required this.album,
    required this.savedAtMs,
    this.coverUrl,
    this.durationMs = 0,
  });

  final String trackId;
  final String path;
  final int bytes;
  final String title;
  final String artist;
  final String album;
  final String? coverUrl;
  final int durationMs;
  final int savedAtMs;

  Track toTrack() => Track(
        id: trackId,
        title: title,
        artist: artist,
        album: album,
        albumArtist: artist,
        duration: Duration(milliseconds: durationMs),
        path: path,
        coverUrl: coverUrl,
        source: TrackSource.local,
        provider: '已下载',
      );

  Map<String, dynamic> toJson() => {
        'trackId': trackId,
        'path': path,
        'bytes': bytes,
        'title': title,
        'artist': artist,
        'album': album,
        'coverUrl': coverUrl,
        'durationMs': durationMs,
        'savedAtMs': savedAtMs,
      };

  factory DownloadedTrack.fromJson(Map<String, dynamic> json) => DownloadedTrack(
        trackId: (json['trackId'] ?? '').toString(),
        path: (json['path'] ?? '').toString(),
        bytes: (json['bytes'] as num?)?.toInt() ?? 0,
        title: (json['title'] ?? '').toString(),
        artist: (json['artist'] ?? '').toString(),
        album: (json['album'] ?? '').toString(),
        coverUrl: json['coverUrl']?.toString(),
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
        savedAtMs: (json['savedAtMs'] as num?)?.toInt() ?? 0,
      );
}

/// Explicit, app-private song downloads. Playback never downloads in the
/// background: a track is only stored when the listener asks for it.
class DownloadService extends ChangeNotifier {
  DownloadService({required Directory directory, http.Client? client})
      : _root = directory,
        _http = client ?? http.Client();

  final Directory _root;
  final http.Client _http;
  final Map<String, DownloadedTrack> _entries = {};
  final Set<String> _downloading = {};
  Future<void> _persistQueue = Future<void>.value();
  String? lastError;

  static Future<DownloadService> create() async {
    final base = await getApplicationSupportDirectory();
    final service = DownloadService(directory: Directory(p.join(base.path, 'downloads')));
    await service.load();
    return service;
  }

  File get _indexFile => File(p.join(_root.path, 'index.json'));

  List<DownloadedTrack> get entries {
    final result = _entries.values.toList()
      ..sort((a, b) => b.savedAtMs.compareTo(a.savedAtMs));
    return List.unmodifiable(result);
  }

  int get count => _entries.length;
  int get usageBytes => _entries.values.fold(0, (sum, item) => sum + item.bytes);
  bool isDownloaded(String trackId) => _entries.containsKey(trackId);
  bool isDownloading(String trackId) => _downloading.contains(trackId);

  String? localUri(Track track) {
    final entry = _entries[track.id];
    if (entry == null) return null;
    final file = File(entry.path);
    return file.existsSync() ? file.uri.toString() : null;
  }

  Future<void> load() async {
    await _root.create(recursive: true);
    try {
      if (await _indexFile.exists()) {
        final raw = jsonDecode(await _indexFile.readAsString());
        if (raw is List) {
          for (final item in raw) {
            if (item is! Map) continue;
            final entry = DownloadedTrack.fromJson(Map<String, dynamic>.from(item));
            final file = File(entry.path);
            if (entry.trackId.isEmpty || !await file.exists()) continue;
            _entries[entry.trackId] = DownloadedTrack(
              trackId: entry.trackId,
              path: entry.path,
              bytes: await file.length(),
              title: entry.title,
              artist: entry.artist,
              album: entry.album,
              coverUrl: entry.coverUrl,
              durationMs: entry.durationMs,
              savedAtMs: entry.savedAtMs,
            );
          }
        }
      }
    } catch (_) {
      _entries.clear();
    }
    await _persist();
    notifyListeners();
  }

  Future<bool> download(Track track) async {
    if (_entries.containsKey(track.id)) return true;
    if (_downloading.contains(track.id)) return false;
    final url = track.streamUrl;
    if (url == null || url.isEmpty) {
      lastError = '这首歌没有下载地址';
      notifyListeners();
      return false;
    }
    _downloading.add(track.id);
    lastError = null;
    notifyListeners();
    File? temp;
    try {
      final request = http.Request('GET', Uri.parse(url));
      request.headers['User-Agent'] = 'Rill/1.1';
      final response = await _http.send(request).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
      final ext = _extensionFor(response.headers['content-type']);
      final hash = sha1.convert(utf8.encode(track.id)).toString();
      final target = File(p.join(_root.path, '$hash$ext'));
      temp = File('${target.path}.part');
      final sink = temp.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.stream) {
          received += chunk.length;
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      if (received <= 0) throw Exception('下载内容为空');
      if (await target.exists()) await target.delete();
      await temp.rename(target.path);
      temp = null;
      _entries[track.id] = DownloadedTrack(
        trackId: track.id,
        path: target.path,
        bytes: received,
        title: track.title,
        artist: track.displayArtist,
        album: track.displayAlbum,
        coverUrl: track.coverUrl,
        durationMs: track.duration.inMilliseconds,
        savedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      await _persist();
      notifyListeners();
      return true;
    } catch (error) {
      lastError = '$error';
      return false;
    } finally {
      if (temp != null) {
        try {
          if (await temp.exists()) await temp.delete();
        } catch (_) {}
      }
      _downloading.remove(track.id);
      notifyListeners();
    }
  }

  Future<int> downloadAll(Iterable<Track> tracks) async {
    var done = 0;
    for (final track in tracks) {
      if (_entries.containsKey(track.id)) continue;
      if (await download(track)) done++;
    }
    return done;
  }

  String _extensionFor(String? contentType) {
    final type = (contentType ?? '').toLowerCase();
    if (type.contains('flac')) return '.flac';
    if (type.contains('ogg') || type.contains('opus')) return '.ogg';
    if (type.contains('mp4') || type.contains('m4a') || type.contains('aac')) return '.m4a';
    if (type.contains('mpeg') || type.contains('mp3')) return '.mp3';
    if (type.contains('wav')) return '.wav';
    return '.audio';
  }

  Future<void> remove(String trackId) async {
    final entry = _entries.remove(trackId);
    if (entry == null) return;
    try {
      final file = File(entry.path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
    await _persist();
    notifyListeners();
  }

  Future<void> clear() async {
    _entries.clear();
    try {
      if (await _root.exists()) {
        await for (final entity in _root.list()) {
          if (entity is File) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }
    } catch (_) {}
    await _persist();
    notifyListeners();
  }

  Future<void> flush() => _persistQueue;

  Future<void> _persist() {
    _persistQueue = _persistQueue.then((_) => _writeIndex());
    return _persistQueue;
  }

  Future<void> _writeIndex() async {
    await _root.create(recursive: true);
    final temp = File('${_indexFile.path}.tmp');
    await temp.writeAsString(
      jsonEncode(_entries.values.map((entry) => entry.toJson()).toList()),
      flush: true,
    );
    await temp.rename(_indexFile.path);
  }

  @override
  void dispose() {
    _http.close();
    super.dispose();
  }
}
