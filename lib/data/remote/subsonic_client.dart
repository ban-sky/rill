import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../models/track.dart';
import 'remote_media.dart';
import 'remote_server.dart';

class SubsonicException implements Exception {
  const SubsonicException(this.code, this.message);

  final int code;
  final String message;

  @override
  String toString() => message;
}

/// Navidrome / Subsonic API client (JSON flavour, token auth).
///
/// The client is intentionally stateless apart from the auth salt; callers can
/// create a new instance for each server and keep it for the whole session.
class SubsonicClient {
  SubsonicClient(this.server, {http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final RemoteServer server;
  final http.Client _http;

  late final String _salt = _randomSalt();
  late final String _token =
      md5.convert(utf8.encode('${server.password}$_salt')).toString();

  String get baseUrl => server.baseUrl;

  static String _randomSalt() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random.secure();
    return List.generate(12, (_) => chars[random.nextInt(chars.length)]).join();
  }

  Map<String, String> get _auth => {
        'u': server.username,
        't': _token,
        's': _salt,
        'v': '1.16.1',
        'c': 'Rill',
      };

  Uri _uri(
    String method,
    Map<String, dynamic> params, {
    bool json = false,
  }) {
    final base = Uri.parse(server.baseUrl);
    var path = base.path;
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return base.replace(
      path: '$path/rest/$method.view',
      queryParameters: <String, dynamic>{
        ..._auth,
        if (json) 'f': 'json',
        ...params,
      },
    );
  }

  Uri streamUri(String songId) => _uri('stream', {'id': songId});

  Uri coverUri(String coverArtId, {int size = 600}) =>
      _uri('getCoverArt', {'id': coverArtId, 'size': '$size'});

  Future<String> ping() async {
    final data = await _get('ping');
    return (data['version'] ?? '').toString();
  }

  Future<List<RemoteAlbum>> getAlbumList2({
    String type = 'newest',
    int size = 50,
    int offset = 0,
  }) async {
    final data = await _get('getAlbumList2', {
      'type': type,
      'size': '${size.clamp(1, 500)}',
      'offset': '$offset',
    });
    final list = _map(data['albumList2']);
    return _maps(list['album']).map(_album).toList();
  }

  Future<RemoteAlbumDetail> getAlbum(String albumId) async {
    final data = await _get('getAlbum', {'id': albumId});
    final raw = _map(data['album']);
    if (raw.isEmpty) {
      throw const SubsonicException(70, '没有找到这张专辑');
    }
    final album = _album(raw);
    final songs = _maps(raw['song'])
        .map((song) => _track(
              song,
              albumName: album.name,
              albumId: album.id,
              albumCoverArt: _string(raw['coverArt']),
              albumYear: album.year,
            ))
        .toList();
    return RemoteAlbumDetail(album: album, songs: songs);
  }

  Future<RemoteSearchResult> search3(String query) async {
    final data = await _get('search3', {
      'query': query,
      'songCount': '40',
      'albumCount': '24',
      'artistCount': '20',
    });
    final result = _map(data['searchResult3']);
    return RemoteSearchResult(
      albums: _maps(result['album']).map(_album).toList(),
      songs: _maps(result['song']).map((song) => _track(song)).toList(),
      artists: _maps(result['artist']).map(_artist).toList(),
    );
  }

  /// Enumerates the whole library using the empty-query `search3` behaviour.
  ///
  /// Navidrome accepts an empty string; older versions need the literal `""`.
  /// We page until a short page arrives or [max] is reached.
  Future<List<Track>> getAllSongs({int max = 2000}) async {
    const pageSize = 500;
    var query = '';
    var offset = 0;
    final tracks = <Track>[];
    var retriedEmptyQuery = false;

    while (tracks.length < max) {
      Map<String, dynamic> data;
      try {
        data = await _get('search3', {
          'query': query,
          'songCount': '$pageSize',
          'songOffset': '$offset',
          'albumCount': '0',
          'artistCount': '0',
        });
      } on SubsonicException {
        if (query.isEmpty && !retriedEmptyQuery) {
          query = '""';
          retriedEmptyQuery = true;
          continue;
        }
        rethrow;
      }

      final result = _map(data['searchResult3']);
      final songs = _maps(result['song']).map((song) => _track(song)).toList();
      if (songs.isEmpty) {
        if (query.isEmpty && !retriedEmptyQuery) {
          query = '""';
          retriedEmptyQuery = true;
          continue;
        }
        break;
      }
      tracks.addAll(songs);
      if (songs.length < pageSize) break;
      offset += songs.length;
    }
    return tracks;
  }

  Future<List<Track>> getRandomSongs({int size = 60}) async {
    final data = await _get('getRandomSongs', {
      'size': '${size.clamp(1, 500)}',
    });
    final raw = _map(data['randomSongs']);
    return _maps(raw['song']).map((song) => _track(song)).toList();
  }

  Future<List<RemoteArtist>> getArtists() async {
    final data = await _get('getArtists');
    final root = _map(data['artists']);
    final flat = <RemoteArtist>[];
    for (final index in _maps(root['index'])) {
      flat.addAll(_maps(index['artist']).map(_artist));
    }
    if (flat.isEmpty) {
      flat.addAll(_maps(root['artist']).map(_artist));
    }
    return flat;
  }

  Future<RemoteArtistDetail> getArtist(String artistId) async {
    final data = await _get('getArtist', {'id': artistId});
    final raw = _map(data['artist']);
    if (raw.isEmpty) {
      throw const SubsonicException(70, '没有找到这位艺人');
    }
    return RemoteArtistDetail(
      artist: _artist(raw),
      albums: _maps(raw['album']).map(_album).toList(),
    );
  }

  Future<List<RemotePlaylist>> getPlaylists() async {
    final data = await _get('getPlaylists');
    final root = _map(data['playlists']);
    return _maps(root['playlist']).map(_playlist).toList();
  }

  Future<RemotePlaylistDetail> getPlaylist(String playlistId) async {
    final data = await _get('getPlaylist', {'id': playlistId});
    final raw = _map(data['playlist']);
    if (raw.isEmpty) {
      throw const SubsonicException(70, '没有找到这个歌单');
    }
    final entries = _maps(raw['entry']).isEmpty
        ? _maps(raw['song'])
        : _maps(raw['entry']);
    final songs = entries.map((song) => _track(song)).toList();
    final cover = songs.where((track) => track.coverUrl != null).firstOrNull;
    return RemotePlaylistDetail(
      playlist: _playlist(raw, coverUrl: cover?.coverUrl),
      songs: songs,
    );
  }

  Future<void> createPlaylist({
    required String name,
    List<Track> tracks = const [],
  }) async {
    final ids = tracks
        .map((track) => track.remoteId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toList();
    await _get('createPlaylist', {
      'name': name,
      if (ids.isNotEmpty) 'songId': ids,
    });
  }

  Future<void> updatePlaylist(
    String playlistId, {
    String? name,
    String? comment,
    List<Track> add = const [],
    List<int> removeIndexes = const [],
  }) async {
    final ids = add
        .map((track) => track.remoteId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toList();
    await _get('updatePlaylist', {
      'playlistId': playlistId,
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (comment != null) 'comment': comment.trim(),
      if (ids.isNotEmpty) 'songIdToAdd': ids,
      if (removeIndexes.isNotEmpty)
        'songIndexToRemove': removeIndexes.map((index) => '$index').toList(),
    });
  }

  Future<void> deletePlaylist(String playlistId) async {
    await _get('deletePlaylist', {'id': playlistId});
  }

  Future<RemoteStarred> getStarred2() async {
    final data = await _get('getStarred2');
    final root = _map(data['starred2']);
    return RemoteStarred(
      songs: _maps(root['song']).map((song) => _track(song)).toList(),
      albums: _maps(root['album']).map(_album).toList(),
      artists: _maps(root['artist']).map(_artist).toList(),
    );
  }

  Future<void> setStar(Track track, {required bool starred}) async {
    final id = track.remoteId;
    if (id == null || id.isEmpty) {
      throw const SubsonicException(0, '这首歌缺少服务器 ID');
    }
    await _get(starred ? 'star' : 'unstar', {'id': id});
  }

  Future<void> setAlbumStar(RemoteAlbum album, {required bool starred}) async {
    await _get(starred ? 'star' : 'unstar', {'albumId': album.id});
  }

  Future<void> setArtistStar(RemoteArtist artist,
      {required bool starred}) async {
    await _get(starred ? 'star' : 'unstar', {'artistId': artist.id});
  }

  Future<void> scrobble(Track track, {bool submission = true}) async {
    final id = track.remoteId;
    if (id == null || id.isEmpty) return;
    await _get('scrobble', {
      'id': id,
      'submission': submission.toString(),
      'time': DateTime.now().millisecondsSinceEpoch.toString(),
    });
  }

  Future<Map<String, dynamic>> _get(
    String method, [
    Map<String, dynamic>? params,
  ]) async {
    final uri = _uri(method, params ?? const {}, json: true);
    http.Response response;
    try {
      response = await _http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const SubsonicException(0, '连接服务器超时，请检查地址和网络');
    } on http.ClientException catch (error) {
      throw SubsonicException(0, '无法连接服务器：${error.message}');
    } catch (error) {
      throw SubsonicException(0, '无法连接服务器：$error');
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const SubsonicException(40, '用户名或密码不正确');
    }
    if (response.statusCode >= 400) {
      throw SubsonicException(
        response.statusCode,
        '服务器返回 HTTP ${response.statusCode}',
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const SubsonicException(
        0,
        '服务器返回的不是 JSON，请确认地址是 Navidrome / Subsonic 的根地址',
      );
    }
    if (decoded is! Map) {
      throw const SubsonicException(0, '服务器返回了无法识别的数据');
    }
    final envelope = _map(decoded['subsonic-response']);
    if (envelope.isEmpty) {
      throw const SubsonicException(0, '服务器没有返回 Subsonic 响应，请检查地址');
    }
    if ((envelope['status'] ?? '') != 'ok') {
      final error = _map(envelope['error']);
      final code = _int(error['code']) ?? 0;
      final message = _string(error['message']);
      throw SubsonicException(
        code,
        message == null || message.isEmpty ? _messageForCode(code) : message,
      );
    }
    return envelope;
  }

  RemoteAlbum _album(Map<String, dynamic> json) {
    final id = _string(json['id']);
    if (id == null) throw const SubsonicException(70, '专辑缺少 ID');
    final coverArt = _string(json['coverArt']) ?? id;
    return RemoteAlbum(
      id: id,
      name: _string(json['name']) ?? _string(json['title']) ?? _string(json['album']) ?? '未知专辑',
      artist: _string(json['artist']) ?? '未知艺人',
      songCount: _int(json['songCount']) ?? 0,
      artistId: _string(json['artistId']),
      coverUrl: coverUri(coverArt).toString(),
      year: _int(json['year']),
      durationSeconds: _int(json['duration']),
      starred: json['starred'] != null,
    );
  }

  RemoteArtist _artist(Map<String, dynamic> json) {
    final id = _string(json['id']) ?? '';
    final coverArt = _string(json['coverArt']);
    return RemoteArtist(
      id: id,
      name: _string(json['name']) ?? '未知艺人',
      albumCount: _int(json['albumCount']) ?? 0,
      coverUrl: coverArt == null ? null : coverUri(coverArt, size: 400).toString(),
      starred: json['starred'] != null,
    );
  }

  RemotePlaylist _playlist(Map<String, dynamic> json, {String? coverUrl}) {
    return RemotePlaylist(
      id: _string(json['id']) ?? '',
      name: _string(json['name']) ?? '未命名歌单',
      songCount: _int(json['songCount']) ?? 0,
      owner: _string(json['owner']) ?? '',
      comment: _string(json['comment']) ?? '',
      durationSeconds: _int(json['duration']) ?? 0,
      coverUrl: coverUrl,
      isPublic: json['public'] == true,
      changedAtMs: _dateMs(json['changed']),
    );
  }

  Track _track(
    Map<String, dynamic> json, {
    String? albumName,
    String? albumId,
    String? albumCoverArt,
    int? albumYear,
  }) {
    final songId = _string(json['id']) ?? '';
    final title = _string(json['title']) ?? _string(json['name']) ?? '未知歌曲';
    final artist = _string(json['artist']) ??
        _string(json['displayArtist']) ??
        '未知艺人';
    final album = albumName ?? _string(json['album']) ?? '未知专辑';
    final albumArtist = _string(json['albumArtist']) ?? artist;
    final remoteAlbum = albumId ?? _string(json['albumId']);
    final coverArt = _string(json['coverArt']) ?? albumCoverArt;
    final duration = Duration(seconds: _int(json['duration']) ?? 0);
    final created = _string(json['created']);

    return Track(
      id: 'srv-${server.id}-$songId',
      title: title,
      artist: artist,
      album: album,
      albumArtist: albumArtist,
      duration: duration,
      streamUrl: streamUri(songId).toString(),
      coverUrl: coverArt == null ? null : coverUri(coverArt).toString(),
      trackNumber: _int(json['track']) ?? 0,
      discNumber: _int(json['discNumber']) ?? 0,
      year: _int(json['year']) ?? albumYear,
      genre: _string(json['genre']) ?? '',
      bitrate: _int(json['bitRate']),
      sampleRate: _int(json['samplingRate']),
      size: _int(json['size']),
      addedAtMs: created == null
          ? 0
          : DateTime.tryParse(created)?.millisecondsSinceEpoch ?? 0,
      source: TrackSource.online,
      provider: server.name,
      license: '来自 ${server.name}',
      albumId:
          remoteAlbum == null ? null : 'srv-album-${server.id}-$remoteAlbum',
      artistId: _string(json['artistId']) == null
          ? null
          : 'srv-artist-${server.id}-${_string(json['artistId'])}',
      remoteId: songId,
      starred: json['starred'] != null,
    );
  }

  static int _dateMs(dynamic value) {
    final text = _string(value);
    if (text == null) return 0;
    return DateTime.tryParse(text)?.millisecondsSinceEpoch ?? 0;
  }

  static String _messageForCode(int code) {
    switch (code) {
      case 40:
        return '用户名或密码不正确';
      case 41:
        return '服务器不支持令牌认证';
      case 50:
        return '没有权限访问这个媒体库';
      case 70:
        return '没有找到请求的内容';
      default:
        return '服务器返回错误（代码 $code）';
    }
  }

  static Map<String, dynamic> _map(dynamic value) {
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    return const {};
  }

  static List<Map<String, dynamic>> _maps(dynamic value) {
    if (value is List) {
      return value.whereType<Map>().map((item) => _map(item)).toList();
    }
    final single = _map(value);
    return single.isEmpty ? const [] : [single];
  }

  static String? _string(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static int? _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
