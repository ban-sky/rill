import 'dart:convert';

import 'package:http/http.dart' as http;

/// Fetches missing cover art from free public catalogues.
///
/// The server's own images always win; this is only a fallback for libraries
/// whose files have no embedded artwork. Results are cached for the session.
class ArtworkService {
  ArtworkService({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  final Map<String, Future<String?>> _cache = {};

  Future<String?> albumCover({
    String? artist,
    String? album,
    String? title,
  }) {
    final key = 'album|${artist ?? ''}|${album ?? ''}|${title ?? ''}'.toLowerCase();
    return _cache.putIfAbsent(key, () => _fetchAlbum(artist, album, title));
  }

  Future<String?> artistImage(String? artist) {
    final key = 'artist|${artist ?? ''}'.toLowerCase();
    return _cache.putIfAbsent(key, () => _fetchArtist(artist));
  }

  Future<String?> _fetchAlbum(String? artist, String? album, String? title) async {
    final a = (artist ?? '').trim();
    final b = (album ?? '').trim();
    final t = (title ?? '').trim();
    if (a.isEmpty && b.isEmpty && t.isEmpty) return null;
    final deezer = await _deezerAlbum(a, b, t);
    if (deezer != null) return deezer;
    return _itunesAlbum(a, b, t);
  }

  Future<String?> _deezerAlbum(String artist, String album, String title) async {
    final query = [artist, album.isNotEmpty ? album : title].where((part) => part.isNotEmpty).join(' ');
    if (query.isEmpty) return null;
    try {
      final uri = Uri.https('api.deezer.com', '/search/album', {'q': query, 'limit': '5'});
      final response = await _http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      final data = json is Map ? json['data'] : null;
      if (data is! List || data.isEmpty) return null;
      Map? best;
      for (final item in data.whereType<Map>()) {
        final foundArtist = ((item['artist'] as Map?)?['name'] ?? '').toString();
        final foundAlbum = (item['title'] ?? '').toString();
        final artistMatch = artist.isEmpty || _similar(artist, foundArtist);
        final albumMatch = album.isEmpty || _similar(album, foundAlbum);
        if (artistMatch && albumMatch) {
          best = item;
          break;
        }
      }
      final picked = best ?? data.whereType<Map>().first;
      final cover = picked['cover_xl'] ?? picked['cover_big'];
      if (cover is String && cover.isNotEmpty) return cover;
    } catch (_) {}
    return null;
  }

  bool _similar(String wanted, String found) {
    String clean(String value) => value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u4e00-\u9fa5]'), '');
    final a = clean(wanted);
    final b = clean(found);
    if (a.isEmpty || b.isEmpty) return false;
    return a.contains(b) || b.contains(a);
  }

  Future<String?> _itunesAlbum(String artist, String album, String title) async {
    final term = [artist, album.isNotEmpty ? album : title].where((part) => part.isNotEmpty).join(' ');
    if (term.isEmpty) return null;
    try {
      final uri = Uri.https('itunes.apple.com', '/search', {
        'term': term,
        'media': 'music',
        'entity': 'album',
        'limit': '1',
      });
      final response = await _http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      final results = json is Map ? json['results'] : null;
      if (results is List && results.isNotEmpty && results.first is Map) {
        final art = (results.first as Map)['artworkUrl100'];
        if (art is String && art.isNotEmpty) {
          return art.replaceAll('100x100bb', '600x600bb');
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String?> _fetchArtist(String? artist) async {
    final name = (artist ?? '').trim();
    if (name.isEmpty) return null;
    final deezer = await _deezerArtist(name);
    if (deezer != null) return deezer;
    return _itunesArtist(name);
  }

  Future<String?> _deezerArtist(String name) async {
    try {
      final uri = Uri.https('api.deezer.com', '/search/artist', {'q': name, 'limit': '1'});
      final response = await _http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      final data = json is Map ? json['data'] : null;
      if (data is List && data.isNotEmpty && data.first is Map) {
        final picture = (data.first as Map)['picture_xl'] ?? (data.first as Map)['picture_big'];
        if (picture is String && picture.isNotEmpty) return picture;
      }
    } catch (_) {}
    return null;
  }

  Future<String?> _itunesArtist(String name) async {
    try {
      final uri = Uri.https('itunes.apple.com', '/search', {
        'term': name,
        'media': 'music',
        'entity': 'musicArtist',
        'limit': '1',
      });
      final response = await _http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      final results = json is Map ? json['results'] : null;
      if (results is List && results.isNotEmpty && results.first is Map) {
        final art = (results.first as Map)['artworkUrl100'];
        if (art is String && art.isNotEmpty) {
          return art.replaceAll('100x100bb', '600x600bb');
        }
      }
    } catch (_) {}
    return null;
  }

  void dispose() => _http.close();
}
