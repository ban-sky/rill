import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:rill/core/utils/lrc_parser.dart';
import 'package:rill/data/models/lyrics.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/state/settings_controller.dart';

/// Resolves lyrics from local files first, then from several free public
/// services. Every provider is best-effort: a failure simply falls through to
/// the next one, and an empty result is cached so the UI does not keep asking.
class LyricsService {
  LyricsService({required SettingsController settings}) : _settings = settings;

  final SettingsController _settings;
  final http.Client _client = http.Client();
  final Map<String, Lyrics?> _cache = <String, Lyrics?>{};
  final Map<String, Future<Lyrics?>> _inflight = <String, Future<Lyrics?>>{};

  static const _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0 Safari/537.36 Rill/1.0';

  static const _timeout = Duration(seconds: 7);

  Future<Lyrics?> getLyrics(Track track, {bool allowNetwork = true}) {
    final key = '${track.id}|${track.title}|${track.artist}';
    if (_cache.containsKey(key)) return Future.value(_cache[key]);
    final pending = _inflight[key];
    if (pending != null) return pending;

    final future = _resolve(track, allowNetwork: allowNetwork).then((value) {
      _cache[key] = value;
      return value;
    }).whenComplete(() {
      _inflight.remove(key);
    });
    _inflight[key] = future;
    return future;
  }

  /// Drops a cached miss/hit so the player's "重新获取" button can ask again.
  void forget(Track track) {
    final prefix = '${track.id}|';
    _cache.removeWhere((key, _) => key.startsWith(prefix));
  }

  Future<Lyrics?> _resolve(Track track, {required bool allowNetwork}) async {
    final local = await _localLyrics(track);
    if (local != null && !local.isEmpty) return local;
    if (!allowNetwork) return local;

    if (_settings.lyricsLrclib) {
      final lyrics = await _fromLrclib(track);
      if (lyrics != null && !lyrics.isEmpty) return lyrics;
    }
    if (_settings.lyricsNetEase) {
      final lyrics = await _fromNetEase(track);
      if (lyrics != null && !lyrics.isEmpty) return lyrics;
    }
    if (_settings.lyricsOvh) {
      final lyrics = await _fromLyricsOvh(track);
      if (lyrics != null && !lyrics.isEmpty) return lyrics;
    }
    return local;
  }

  Future<Lyrics?> _localLyrics(Track track) async {
    if (!track.isLocal || track.path == null) return null;
    final sidecar = await _readSidecar(track.path!);
    if (sidecar != null && sidecar.trim().isNotEmpty) {
      return parseLrc(sidecar, provider: '本地 LRC');
    }
    final embedded = track.embeddedLyrics;
    if (embedded != null && embedded.trim().isNotEmpty) {
      final looksSynced =
          RegExp(r'\[\d{1,3}:\d{1,2}').hasMatch(embedded);
      if (looksSynced) return parseLrc(embedded, provider: '内嵌歌词');
      return Lyrics.unsynced(embedded, '内嵌歌词');
    }
    return null;
  }

  Future<String?> _readSidecar(String audioPath) async {
    final base = audioPath.substring(0, audioPath.length - p.extension(audioPath).length);
    for (final extension in const ['lrc', 'LRC', 'Lrc']) {
      final file = File('$base.$extension');
      if (await file.exists()) {
        try {
          return utf8.decode(await file.readAsBytes(), allowMalformed: true);
        } catch (_) {
          return null;
        }
      }
    }
    return null;
  }

  Future<Lyrics?> _fromLrclib(Track track) async {
    try {
      final duration = track.duration.inSeconds;
      final exact = Uri.https('lrclib.net', '/api/get', <String, String>{
        'artist_name': track.displayArtist,
        'track_name': track.title,
        'album_name': track.displayAlbum,
        if (duration > 0) 'duration': '$duration',
      });
      var response = await _client
          .get(exact, headers: {'User-Agent': _userAgent})
          .timeout(_timeout);
      if (response.statusCode == 200) {
        final lyrics = _lyricsFromLrclibJson(
          jsonDecode(response.body),
          provider: 'LRCLIB',
        );
        if (lyrics != null && !lyrics.isEmpty) return lyrics;
      }

      final search = Uri.https('lrclib.net', '/api/search', <String, String>{
        'q': '${track.displayArtist} ${track.title}'.trim(),
      });
      response = await _client
          .get(search, headers: {'User-Agent': _userAgent})
          .timeout(_timeout);
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return null;
      Lyrics? plainFallback;
      for (final item in decoded) {
        if (item is! Map) continue;
        final lyrics = _lyricsFromLrclibJson(
          Map<String, dynamic>.from(item),
          provider: 'LRCLIB',
        );
        if (lyrics == null || lyrics.isEmpty) continue;
        if (lyrics.synced) return lyrics;
        plainFallback ??= lyrics;
      }
      return plainFallback;
    } catch (_) {
      return null;
    }
  }

  Lyrics? _lyricsFromLrclibJson(Object? decoded, {required String provider}) {
    if (decoded is! Map) return null;
    if (decoded['instrumental'] == true) return null;
    final synced = decoded['syncedLyrics'];
    if (synced is String && synced.trim().isNotEmpty) {
      return parseLrc(synced, provider: provider);
    }
    final plain = decoded['plainLyrics'];
    if (plain is String && plain.trim().isNotEmpty) {
      return Lyrics.unsynced(plain, provider);
    }
    return null;
  }

  Future<Lyrics?> _fromNetEase(Track track) async {
    try {
      final query = '${track.displayArtist} ${track.title}'.trim();
      final search = Uri.https('music.163.com', '/api/search/get', <String, String>{
        's': query,
        'type': '1',
        'limit': '5',
        'offset': '0',
      });
      final searchResponse = await _client.get(
        search,
        headers: {
          'User-Agent': _userAgent,
          'Referer': 'https://music.163.com/',
        },
      ).timeout(_timeout);
      if (searchResponse.statusCode != 200) return null;
      final decoded = jsonDecode(searchResponse.body);
      if (decoded is! Map) return null;
      final result = decoded['result'];
      if (result is! Map) return null;
      final songs = result['songs'];
      if (songs is! List || songs.isEmpty) return null;
      final first = songs.first;
      if (first is! Map) return null;
      final id = first['id'];
      if (id == null) return null;

      final lyricUri = Uri.https('music.163.com', '/api/song/lyric', <String, String>{
        'id': '$id',
        'lv': '1',
        'kv': '1',
        'tv': '-1',
      });
      final lyricResponse = await _client.get(
        lyricUri,
        headers: {
          'User-Agent': _userAgent,
          'Referer': 'https://music.163.com/',
        },
      ).timeout(_timeout);
      if (lyricResponse.statusCode != 200) return null;
      final lyricJson = jsonDecode(lyricResponse.body);
      if (lyricJson is! Map) return null;
      if (lyricJson['nolyric'] == true) return null;
      final lrc = lyricJson['lrc'];
      if (lrc is! Map) return null;
      final raw = lrc['lyric'];
      if (raw is! String || raw.trim().isEmpty) return null;
      final original = parseLrc(raw, provider: '网易云音乐');

      final translationRoot = lyricJson['tlyric'];
      if (translationRoot is Map) {
        final translationRaw = translationRoot['lyric'];
        if (translationRaw is String && translationRaw.trim().isNotEmpty) {
          final translation = parseLrc(translationRaw, provider: '网易云音乐');
          return _mergeTranslation(original, translation);
        }
      }
      return original;
    } catch (_) {
      return null;
    }
  }

  Future<Lyrics?> _fromLyricsOvh(Track track) async {
    try {
      final artist = Uri.encodeComponent(track.displayArtist);
      final title = Uri.encodeComponent(track.title);
      final uri = Uri.parse('https://api.lyrics.ovh/v1/$artist/$title');
      final response = await _client
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(_timeout);
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return null;
      final text = decoded['lyrics'];
      if (text is! String || text.trim().isEmpty) return null;
      return Lyrics.unsynced(text.trim(), 'lyrics.ovh');
    } catch (_) {
      return null;
    }
  }

  Lyrics _mergeTranslation(Lyrics original, Lyrics translation) {
    if (!original.synced || !translation.synced) return original;
    final byTime = <int, String>{};
    for (final line in translation.lines) {
      final time = line.time;
      if (time != null && line.text.trim().isNotEmpty) {
        byTime[time.inMilliseconds] = line.text;
      }
    }
    if (byTime.isEmpty) return original;
    return Lyrics(
      lines: original.lines.map((line) {
        final time = line.time;
        if (time == null || line.translation != null) return line;
        final translated = byTime[time.inMilliseconds];
        return translated == null ? line : line.copyWith(translation: translated);
      }).toList(growable: false),
      synced: true,
      provider: original.provider,
      plain: original.plain,
    );
  }

  void clearCache() {
    _cache.clear();
  }

  void dispose() {
    _client.close();
  }
}
