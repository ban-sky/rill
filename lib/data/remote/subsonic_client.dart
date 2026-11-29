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

/// Minimal Navidrome / Subsonic API client (JSON flavour, token auth).
class SubsonicClient {
  SubsonicClient(this.server, {http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final RemoteServer server;
  final http.Client _http;

  late final String _salt = _randomSalt();
  late final String _token = md5.convert(utf8.encode('${server.password}$_salt')).toString();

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

  Uri _uri(String method, Map<String, String> params, {bool json = false}) {
    final base = Uri.parse(server.baseUrl);
    var path = base.path;
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return base.replace(
      path: '$path/rest/$method.view',
      queryParameters: {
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
      'artistCount': '0',
    });
    final result = _map(data['searchResult3']);
    return RemoteSearchResult(
      albums: _maps(result['album']).map(_album).toList(),
      songs: _maps(result['song']).map((song) => _track(song)).toList(),
    );
  }

  Future<Map<String, dynamic>> _get(String method, [Map<String, String>? params]) async {
    final uri = _uri(method, params ?? const {}, json: true);
    http.Response response;
    try {
      response = await _http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));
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
      throw SubsonicException(response.statusCode, '服务器返回 HTTP ${response.statusCode}');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const SubsonicException(0, '服务器返回的不是 JSON，请确认地址是 Navidrome / Subsonic 的根地址');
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
      name: _string(json['name']) ?? _string(json['title']) ?? '未知专辑',
      artist: _string(json['artist']) ?? '未知艺人',
      songCount: _int(json['songCount']) ?? 0,
      coverUrl: coverUri(coverArt).toString(),
      year: _int(json['year']),
      durationSeconds: _int(json['duration']),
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
    final artist = _string(json['artist']) ?? _string(json['displayArtist']) ?? '未知艺人';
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
      addedAtMs: created == null ? 0 : DateTime.tryParse(created)?.millisecondsSinceEpoch ?? 0,
      source: TrackSource.online,
      provider: server.name,
      license: '来自 ${server.name}',
      albumId: remoteAlbum == null ? null : 'srv-album-${server.id}-$remoteAlbum',
      artistId: _string(json['artistId']) == null
          ? null
          : 'srv-artist-${server.id}-${_string(json['artistId'])}',
    );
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
    if (value is Map) return value.map((key, item) => MapEntry(key.toString(), item));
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
