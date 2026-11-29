import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/state/settings_controller.dart';

class CachedTrack {
  CachedTrack({
    required this.trackId,
    required this.path,
    required this.bytes,
    required this.title,
    required this.artist,
    required this.savedAtMs,
    required this.lastUsedMs,
    this.coverUrl,
    this.durationMs = 0,
  });

  final String trackId;
  final String path;
  final int bytes;
  final String title;
  final String artist;
  final String? coverUrl;
  final int durationMs;
  final int savedAtMs;
  int lastUsedMs;

  Track toTrack() => Track(
        id: trackId,
        title: title,
        artist: artist,
        album: '',
        albumArtist: artist,
        duration: Duration(milliseconds: durationMs),
        path: path,
        coverUrl: coverUrl,
        source: TrackSource.online,
        provider: '本地缓存',
        license: '离线缓存',
      );

  Map<String, dynamic> toJson() => {
        'trackId': trackId,
        'path': path,
        'bytes': bytes,
        'title': title,
        'artist': artist,
        'coverUrl': coverUrl,
        'durationMs': durationMs,
        'savedAtMs': savedAtMs,
        'lastUsedMs': lastUsedMs,
      };

  factory CachedTrack.fromJson(Map<String, dynamic> json) => CachedTrack(
        trackId: (json['trackId'] ?? '').toString(),
        path: (json['path'] ?? '').toString(),
        bytes: (json['bytes'] as num?)?.toInt() ?? 0,
        title: (json['title'] ?? '').toString(),
        artist: (json['artist'] ?? '').toString(),
        coverUrl: json['coverUrl']?.toString(),
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
        savedAtMs: (json['savedAtMs'] as num?)?.toInt() ?? 0,
        lastUsedMs: (json['lastUsedMs'] as num?)?.toInt() ?? 0,
      );
}

/// Stores full tracks while they are streamed, so the next play is local.
/// The cache is app-private and trimmed to the user's storage limit.
class StreamCacheService extends ChangeNotifier {
  StreamCacheService({
    required SettingsController settings,
    required Directory directory,
    http.Client? client,
  })  : _settings = settings,
        _root = directory,
        _http = client ?? http.Client();

  final SettingsController _settings;
  final Directory _root;
  final http.Client _http;
  final Map<String, CachedTrack> _entries = {};
  final Set<String> _downloading = {};
  Future<void> _persistQueue = Future<void>.value();

  File get _indexFile => File(p.join(_root.path, 'index.json'));

  bool get enabled => _settings.streamCacheEnabled;
  int get limitMb => _settings.streamCacheLimitMb;
  int get limitBytes => limitMb * 1024 * 1024;
  String? get activeTrackId => _activeTrackId;
  String? _activeTrackId;
  String? lastError;
  int _usageBytes = 0;

  int get usageBytes => _usageBytes;
  double get usageRatio =>
      limitBytes <= 0 ? 0 : (_usageBytes / limitBytes).clamp(0.0, 1.0);

  List<CachedTrack> get entries {
    final result = _entries.values.toList()
      ..sort((a, b) => b.lastUsedMs.compareTo(a.lastUsedMs));
    return List.unmodifiable(result);
  }

  bool isDownloading(String trackId) => _downloading.contains(trackId);

  Future<void> load() async {
    await _root.create(recursive: true);
    try {
      if (await _indexFile.exists()) {
        final raw = jsonDecode(await _indexFile.readAsString());
        if (raw is List) {
          for (final item in raw) {
            if (item is! Map) continue;
            var entry = CachedTrack.fromJson(Map<String, dynamic>.from(item));
            final file = File(entry.path);
            if (entry.trackId.isEmpty || !await file.exists()) continue;
            final size = await file.length();
            entry = CachedTrack(
              trackId: entry.trackId,
              path: entry.path,
              bytes: size,
              title: entry.title,
              artist: entry.artist,
              coverUrl: entry.coverUrl,
              durationMs: entry.durationMs,
              savedAtMs: entry.savedAtMs,
              lastUsedMs: entry.lastUsedMs,
            );
            _entries[entry.trackId] = entry;
          }
        }
      }
    } catch (_) {
      _entries.clear();
    }
    await _recount();
    await _persist();
    notifyListeners();
  }

  /// Returns a local URI when cached, otherwise the stream URI. Downloading
  /// starts in the background so playback never waits for the whole file.
  Future<String> playbackUri(Track track) async {
    if (!enabled) return track.playUri ?? '';
    final cached = _entries[track.id];
    if (cached != null) {
      final file = File(cached.path);
      if (await file.exists()) {
        cached.lastUsedMs = DateTime.now().millisecondsSinceEpoch;
        unawaited(_persist());
        return file.uri.toString();
      }
      _entries.remove(track.id);
      await _recount();
    }
    if (track.streamUrl != null && track.streamUrl!.isNotEmpty) {
      unawaited(_download(track));
    }
    return track.playUri ?? '';
  }

  void setActive(String? trackId) {
    _activeTrackId = trackId;
  }

  Future<void> flush() => _persistQueue;

  Future<void> _download(Track track) async {
    if (!enabled || _downloading.contains(track.id)) return;
    final url = track.streamUrl;
    if (url == null || url.isEmpty) return;
    if (_entries.containsKey(track.id)) return;
    _downloading.add(track.id);
    notifyListeners();
    File? temp;
    try {
      final request = http.Request('GET', Uri.parse(url));
      request.headers['User-Agent'] = 'Rill/1.0';
      final response =
          await _http.send(request).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final total = response.contentLength ?? 0;
      if (total > limitBytes && limitBytes > 0) {
        throw Exception('文件超过缓存上限');
      }
      final ext = _extensionFor(response.headers['content-type']);
      final hash = sha1.convert(utf8.encode(track.id)).toString();
      final target = File(p.join(_root.path, '$hash$ext'));
      temp = File('${target.path}.part');
      final sink = temp.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.stream) {
          received += chunk.length;
          if (limitBytes > 0 && received > limitBytes) {
            throw Exception('文件超过缓存上限');
          }
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      if (!enabled) {
        await _deleteQuietly(temp);
        return;
      }
      await temp.rename(target.path);
      final entry = CachedTrack(
        trackId: track.id,
        path: target.path,
        bytes: received,
        title: track.title,
        artist: track.displayArtist,
        coverUrl: track.coverUrl,
        durationMs: track.duration.inMilliseconds,
        savedAtMs: DateTime.now().millisecondsSinceEpoch,
        lastUsedMs: DateTime.now().millisecondsSinceEpoch,
      );
      _entries[track.id] = entry;
      await _recount();
      await _enforceLimit();
      await _persist();
      lastError = null;
    } catch (error) {
      lastError = '$error';
      await _deleteQuietly(temp);
    } finally {
      _downloading.remove(track.id);
      notifyListeners();
    }
  }

  String _extensionFor(String? contentType) {
    final type = (contentType ?? '').toLowerCase();
    if (type.contains('flac')) return '.flac';
    if (type.contains('ogg') || type.contains('opus')) return '.ogg';
    if (type.contains('mp4') || type.contains('m4a') || type.contains('aac')) {
      return '.m4a';
    }
    if (type.contains('mpeg') || type.contains('mp3')) return '.mp3';
    if (type.contains('wav')) return '.wav';
    return '.audio';
  }

  Future<void> _recount() async {
    var total = 0;
    for (final entry in _entries.values) {
      total += entry.bytes;
    }
    _usageBytes = total;
  }

  Future<void> _enforceLimit() async {
    if (limitBytes <= 0) return;
    final sorted = _entries.values.toList()
      ..sort((a, b) => a.lastUsedMs.compareTo(b.lastUsedMs));
    for (final entry in sorted) {
      if (_usageBytes <= limitBytes) break;
      if (entry.trackId == _activeTrackId) continue;
      await _deleteQuietly(File(entry.path));
      _entries.remove(entry.trackId);
      _usageBytes -= entry.bytes;
    }
  }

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

  Future<void> _deleteQuietly(File? file) async {
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> remove(String trackId) async {
    final entry = _entries.remove(trackId);
    if (entry == null) return;
    await _deleteQuietly(File(entry.path));
    await _recount();
    await _persist();
    notifyListeners();
  }

  Future<void> clear() async {
    _entries.clear();
    _usageBytes = 0;
    if (await _root.exists()) {
      try {
        await for (final entity in _root.list()) {
          if (entity is File) await _deleteQuietly(entity);
        }
      } catch (_) {}
    }
    await _persist();
    notifyListeners();
  }

  void _onSettingsChanged() {
    if (!enabled) return;
    unawaited(_enforceLimit().then((_) => _persist()));
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    _http.close();
    super.dispose();
  }

  static Future<StreamCacheService> create(SettingsController settings) async {
    final support = await getApplicationSupportDirectory();
    final service = StreamCacheService(
      settings: settings,
      directory: Directory(p.join(support.path, 'stream_cache')),
    );
    await service.load();
    return service;
  }
}
