import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:rill/data/models/track.dart';
import 'package:rill/state/settings_controller.dart';

enum OnlineProvider { audius, itunes, archive, jamendo }

extension OnlineProviderInfo on OnlineProvider {
  String get label => switch (this) {
        OnlineProvider.audius => 'Audius',
        OnlineProvider.itunes => 'iTunes',
        OnlineProvider.archive => 'Internet Archive',
        OnlineProvider.jamendo => 'Jamendo',
      };

  String get description => switch (this) {
        OnlineProvider.audius => '独立音乐人开放曲库，可完整播放',
        OnlineProvider.itunes => '30 秒试听片段，仅作检索体验',
        OnlineProvider.archive => '公共领域录音，可完整播放',
        OnlineProvider.jamendo => 'CC 授权音乐，需免费 Client ID',
      };

  String get license => switch (this) {
        OnlineProvider.audius => 'Audius 开放曲库',
        OnlineProvider.itunes => 'iTunes 试听片段',
        OnlineProvider.archive => '公共领域 / Internet Archive',
        OnlineProvider.jamendo => 'Jamendo CC 授权',
      };
}

class OnlineProviderResult {
  const OnlineProviderResult({
    required this.provider,
    required this.tracks,
    this.error,
  });

  final OnlineProvider provider;
  final List<Track> tracks;
  final String? error;
}

class OnlineSearchOutcome {
  const OnlineSearchOutcome({
    required this.providers,
    required this.tracks,
  });

  final List<OnlineProviderResult> providers;
  final List<Track> tracks;

  int get total => tracks.length;

  bool get hasError =>
      providers.isNotEmpty && providers.every((item) => item.error != null);
}

class OnlineMusicService {
  OnlineMusicService({required SettingsController settings}) : _settings = settings;

  final SettingsController _settings;
  final http.Client _client = http.Client();

  static const _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0 Safari/537.36 Rill/1.0';
  static const _timeout = Duration(seconds: 8);

  Future<OnlineSearchOutcome> search(String query, {int limit = 8}) async {
    final q = query.trim();
    if (q.isEmpty) {
      return const OnlineSearchOutcome(providers: [], tracks: []);
    }

    final tasks = <Future<OnlineProviderResult>>[];
    if (_settings.onlineAudius) {
      tasks.add(_audius(q, limit));
    }
    if (_settings.onlineItunes) {
      tasks.add(_itunes(q, limit));
    }
    if (_settings.onlineArchive) {
      tasks.add(_archive(q, limit));
    }
    if (_settings.onlineJamendo) {
      tasks.add(_jamendo(q, limit));
    }

    final results = await Future.wait(tasks);
    final seen = <String>{};
    final merged = <Track>[];
    for (final result in results) {
      for (final track in result.tracks) {
        final key = _dedupeKey(track);
        if (seen.add(key)) merged.add(track);
      }
    }
    return OnlineSearchOutcome(providers: results, tracks: merged);
  }

  String _dedupeKey(Track track) {
    final title = track.title
        .toLowerCase()
        .replaceAll(RegExp(r'[\(\[].*?[\)\]]'), '')
        .replaceAll(RegExp(r'[^a-z0-9\u4e00-\u9fa5]+'), '')
        .trim();
    final artist = track.artist
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\u4e00-\u9fa5]+'), '')
        .trim();
    return '$title|$artist';
  }

  Future<OnlineProviderResult> _audius(String query, int limit) async {
    try {
      final uri = Uri.https('api.audius.co', '/v1/tracks/search', {
        'query': query,
        'app_name': 'Rill',
        'limit': '$limit',
      });
      final response = await _client
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(_timeout);
      if (response.statusCode != 200) {
        return OnlineProviderResult(
          provider: OnlineProvider.audius,
          tracks: const [],
          error: 'HTTP ${response.statusCode}',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['data'] is! List) {
        return const OnlineProviderResult(
          provider: OnlineProvider.audius,
          tracks: [],
          error: '返回格式异常',
        );
      }
      final tracks = <Track>[];
      for (final item in decoded['data'] as List) {
        if (item is! Map) continue;
        if (item['is_streamable'] == false) continue;
        final id = item['id'];
        final title = item['title'];
        if (id == null || title is! String || title.trim().isEmpty) continue;
        final user = item['user'];
        final artist = user is Map && user['name'] is String
            ? user['name'] as String
            : 'Audius 艺人';
        final rawDuration = item['duration'];
        final duration = rawDuration is num
            ? Duration(seconds: rawDuration.toInt())
            : Duration.zero;
        final artwork = item['artwork'];
        String? cover;
        if (artwork is Map) {
          for (final key in const ['480x480', '1000x1000', '150x150']) {
            final value = artwork[key];
            if (value is String && value.isNotEmpty) {
              cover = value;
              break;
            }
          }
        }
        tracks.add(
          Track(
            id: 'audius-$id',
            title: title.trim(),
            artist: artist,
            album: 'Audius',
            albumArtist: artist,
            duration: duration,
            streamUrl:
                'https://api.audius.co/v1/tracks/$id/stream?app_name=Rill',
            coverUrl: cover,
            source: TrackSource.online,
            provider: OnlineProvider.audius.label,
            license: OnlineProvider.audius.license,
            genre: '电子 / 独立',
          ),
        );
      }
      return OnlineProviderResult(
        provider: OnlineProvider.audius,
        tracks: tracks,
      );
    } catch (error) {
      return OnlineProviderResult(
        provider: OnlineProvider.audius,
        tracks: const [],
        error: _shortError(error),
      );
    }
  }

  Future<OnlineProviderResult> _itunes(String query, int limit) async {
    try {
      final uri = Uri.https('itunes.apple.com', '/search', {
        'term': query,
        'media': 'music',
        'entity': 'song',
        'limit': '$limit',
      });
      final response = await _client
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(_timeout);
      if (response.statusCode != 200) {
        return OnlineProviderResult(
          provider: OnlineProvider.itunes,
          tracks: const [],
          error: 'HTTP ${response.statusCode}',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['results'] is! List) {
        return const OnlineProviderResult(
          provider: OnlineProvider.itunes,
          tracks: [],
          error: '返回格式异常',
        );
      }
      final tracks = <Track>[];
      for (final item in decoded['results'] as List) {
        if (item is! Map) continue;
        final preview = item['previewUrl'];
        final title = item['trackName'];
        if (preview is! String || preview.isEmpty) continue;
        if (title is! String || title.trim().isEmpty) continue;
        final artist = item['artistName'] is String
            ? item['artistName'] as String
            : '未知艺人';
        final album = item['collectionName'] is String
            ? item['collectionName'] as String
            : 'iTunes';
        final millis = item['trackTimeMillis'];
        final artwork = item['artworkUrl100'];
        final cover = artwork is String
            ? artwork.replaceAll('100x100bb', '600x600bb')
            : null;
        tracks.add(
          Track(
            id: 'itunes-${item['trackId'] ?? title.hashCode}',
            title: title.trim(),
            artist: artist,
            album: album,
            albumArtist: artist,
            duration:
                millis is num ? Duration(milliseconds: millis.toInt()) : Duration.zero,
            streamUrl: preview,
            coverUrl: cover,
            source: TrackSource.online,
            provider: OnlineProvider.itunes.label,
            isPreview: true,
            license: OnlineProvider.itunes.license,
            genre: item['primaryGenreName'] is String
                ? item['primaryGenreName'] as String
                : '',
          ),
        );
      }
      return OnlineProviderResult(
        provider: OnlineProvider.itunes,
        tracks: tracks,
      );
    } catch (error) {
      return OnlineProviderResult(
        provider: OnlineProvider.itunes,
        tracks: const [],
        error: _shortError(error),
      );
    }
  }

  Future<OnlineProviderResult> _archive(String query, int limit) async {
    try {
      final searchUrl = Uri.parse(
        'https://archive.org/advancedsearch.php?'
        'q=${Uri.encodeQueryComponent('($query) AND mediatype:(audio)')}'
        '&fl[]=identifier&fl[]=title&fl[]=creator&fl[]=year'
        '&rows=$limit&page=1&output=json',
      );
      final response = await _client
          .get(searchUrl, headers: {'User-Agent': _userAgent})
          .timeout(_timeout);
      if (response.statusCode != 200) {
        return OnlineProviderResult(
          provider: OnlineProvider.archive,
          tracks: const [],
          error: 'HTTP ${response.statusCode}',
        );
      }
      final decoded = jsonDecode(response.body);
      final docs = decoded is Map
          ? (decoded['response'] is Map
              ? (decoded['response'] as Map)['docs']
              : null)
          : null;
      if (docs is! List) {
        return const OnlineProviderResult(
          provider: OnlineProvider.archive,
          tracks: [],
          error: '返回格式异常',
        );
      }

      final tracks = <Track>[];
      final candidates = docs.whereType<Map>().take(6).toList(growable: false);
      final metadataList = await Future.wait(
        candidates.map((doc) => _archiveMetadata('${doc['identifier']}')),
      );
      for (var index = 0; index < candidates.length; index++) {
        final doc = candidates[index];
        final metadata = metadataList[index];
        if (metadata == null) continue;
        final identifier = '${doc['identifier']}';
        final files = metadata['files'];
        if (files is! List) continue;
        Map? audioFile;
        for (final file in files) {
          if (file is! Map) continue;
          final name = file['name'];
          if (name is! String) continue;
          final lower = name.toLowerCase();
          final isAudio = lower.endsWith('.mp3') ||
              lower.endsWith('.ogg') ||
              lower.endsWith('.m4a') ||
              lower.endsWith('.flac');
          if (!isAudio) continue;
          final format = '${file['format']}'.toLowerCase();
          if (audioFile == null ||
              format.contains('vbr') ||
              format == 'mp3') {
            audioFile = file;
            if (format.contains('vbr')) break;
          }
        }
        if (audioFile == null) continue;
        final fileName = '${audioFile['name']}';
        final title = _stringValue(doc['title']) ?? identifier;
        final creator = _stringValue(doc['creator']) ?? 'Internet Archive';
        final length = double.tryParse('${audioFile['length']}') ?? 0;
        tracks.add(
          Track(
            id: 'ia-$identifier-${fileName.hashCode}',
            title: title,
            artist: creator,
            album: _stringValue(metadata['metadata'] is Map
                    ? (metadata['metadata'] as Map)['title']
                    : null) ??
                title,
            albumArtist: creator,
            duration: Duration(seconds: length.round()),
            streamUrl: 'https://archive.org/download/'
                '${Uri.encodeComponent(identifier)}/'
                '${fileName.split('/').map(Uri.encodeComponent).join('/')}',
            coverUrl: 'https://archive.org/services/img/$identifier',
            source: TrackSource.online,
            provider: OnlineProvider.archive.label,
            license: OnlineProvider.archive.license,
            year: int.tryParse('${doc['year']}'),
          ),
        );
      }
      return OnlineProviderResult(
        provider: OnlineProvider.archive,
        tracks: tracks,
      );
    } catch (error) {
      return OnlineProviderResult(
        provider: OnlineProvider.archive,
        tracks: const [],
        error: _shortError(error),
      );
    }
  }

  Future<Map<String, dynamic>?> _archiveMetadata(String identifier) async {
    try {
      final response = await _client
          .get(
            Uri.https('archive.org', '/metadata/$identifier'),
            headers: {'User-Agent': _userAgent},
          )
          .timeout(_timeout);
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  String? _stringValue(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    if (value is List && value.isNotEmpty) {
      final first = value.first;
      if (first is String && first.trim().isNotEmpty) return first.trim();
    }
    return null;
  }

  Future<OnlineProviderResult> _jamendo(String query, int limit) async {
    final clientId = _settings.jamendoClientId.trim();
    if (clientId.isEmpty) {
      return const OnlineProviderResult(
        provider: OnlineProvider.jamendo,
        tracks: [],
        error: '未配置 Jamendo Client ID',
      );
    }
    try {
      final uri = Uri.https('api.jamendo.com', '/v3.0/tracks/', {
        'client_id': clientId,
        'format': 'json',
        'limit': '$limit',
        'search': query,
        'audioformat': 'mp32',
        'include': 'musicinfo',
      });
      final response = await _client
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(_timeout);
      if (response.statusCode != 200) {
        return OnlineProviderResult(
          provider: OnlineProvider.jamendo,
          tracks: const [],
          error: 'HTTP ${response.statusCode}',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['results'] is! List) {
        return const OnlineProviderResult(
          provider: OnlineProvider.jamendo,
          tracks: [],
          error: '返回格式异常',
        );
      }
      final tracks = <Track>[];
      for (final item in decoded['results'] as List) {
        if (item is! Map) continue;
        final audio = item['audio'];
        final title = item['name'];
        if (audio is! String || audio.isEmpty) continue;
        if (title is! String || title.trim().isEmpty) continue;
        final artist = item['artist_name'] is String
            ? item['artist_name'] as String
            : 'Jamendo 艺人';
        final duration = item['duration'];
        tracks.add(
          Track(
            id: 'jamendo-${item['id']}',
            title: title.trim(),
            artist: artist,
            album: item['album_name'] is String
                ? item['album_name'] as String
                : 'Jamendo',
            albumArtist: artist,
            duration:
                duration is num ? Duration(seconds: duration.toInt()) : Duration.zero,
            streamUrl: audio,
            coverUrl: item['image'] is String ? item['image'] as String : null,
            source: TrackSource.online,
            provider: OnlineProvider.jamendo.label,
            license: OnlineProvider.jamendo.license,
            genre: item['genre'] is String ? item['genre'] as String : '',
          ),
        );
      }
      return OnlineProviderResult(
        provider: OnlineProvider.jamendo,
        tracks: tracks,
      );
    } catch (error) {
      return OnlineProviderResult(
        provider: OnlineProvider.jamendo,
        tracks: const [],
        error: _shortError(error),
      );
    }
  }

  String _shortError(Object error) {
    final text = error.toString();
    if (text.contains('TimeoutException')) return '请求超时';
    if (text.length > 80) return '${text.substring(0, 80)}…';
    return text;
  }

  void dispose() {
    _client.close();
  }
}
