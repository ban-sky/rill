import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:rill/core/utils/mime.dart';
import 'package:rill/data/models/album.dart';
import 'package:rill/data/models/artist.dart';
import 'package:rill/data/models/lyrics.dart';
import 'package:rill/data/models/track.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

/// Adapter between the HTTP API and the app's live library state. Keeping this
/// as a plain interface makes the Subsonic layer unit-testable without Flutter.
class SubsonicDataSource {
  const SubsonicDataSource({
    required this.songs,
    required this.albums,
    required this.artists,
    required this.trackById,
    required this.albumById,
    required this.artistById,
    required this.lyricsFor,
    required this.isStarred,
    required this.setStarred,
    required this.isScanning,
    required this.requestScan,
  });

  final List<Track> Function() songs;
  final List<Album> Function() albums;
  final List<Artist> Function() artists;
  final Track? Function(String id) trackById;
  final Album? Function(String id) albumById;
  final Artist? Function(String id) artistById;
  final Future<Lyrics?> Function(Track track) lyricsFor;
  final bool Function(String id) isStarred;
  final void Function(String id, bool starred) setStarred;
  final bool Function() isScanning;
  final Future<void> Function() requestScan;
}

class SubsonicServer {
  SubsonicServer({
    required this.data,
    required this.username,
    required this.password,
    required this.port,
    this.serverName = '溪音 Rill',
  });

  final SubsonicDataSource data;
  final String username;
  final String password;
  final int port;
  final String serverName;

  HttpServer? _httpServer;
  String? _baseUrl;

  bool get isRunning => _httpServer != null;
  String? get baseUrl => _baseUrl;

  Future<void> start() async {
    if (_httpServer != null) return;
    final server = await shelf_io.serve(
      handle,
      InternetAddress.anyIPv4,
      port,
    );
    _httpServer = server;
    final address = await detectLanAddress();
    _baseUrl = 'http://$address:${server.port}';
  }

  Future<void> stop() async {
    final server = _httpServer;
    _httpServer = null;
    _baseUrl = null;
    if (server != null) {
      await server.close(force: true);
    }
  }

  static Future<String> detectLanAddress() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.isLoopback) continue;
          if (address.address.startsWith('169.254.')) continue;
          return address.address;
        }
      }
    } catch (_) {
      // Fall through to loopback.
    }
    return '127.0.0.1';
  }

  Future<Response> handle(Request request) async {
    final path = request.requestedUri.path;
    final headers = <String, String>{
      'access-control-allow-origin': '*',
      'access-control-allow-methods': 'GET, OPTIONS',
      'access-control-allow-headers': 'Authorization, Range, Content-Type',
    };
    if (request.method == 'OPTIONS') {
      return Response(204, headers: headers);
    }
    if (request.method != 'GET' && request.method != 'HEAD') {
      return Response(405, body: 'Method Not Allowed', headers: headers);
    }
    if (path == '/' || path.isEmpty) {
      return Response.ok(
        _statusPage(),
        headers: {
          ...headers,
          'content-type': 'text/html; charset=utf-8',
        },
      );
    }
    if (!path.startsWith('/rest')) {
      return Response.notFound('Not Found', headers: headers);
    }

    final segments = path.split('/').where((part) => part.isNotEmpty).toList();
    if (segments.length < 2) {
      return _xmlResponse(_envelope('', code: 0, message: 'Missing method'));
    }
    final method = segments[1].replaceAll(RegExp(r'\.view$'), '');
    final params = request.requestedUri.queryParameters;

    if (!_authenticate(params)) {
      return _xmlResponse(
        _envelope(
          '',
          code: 40,
          message: 'Wrong username or password',
        ),
        headers: headers,
      );
    }

    try {
      final response = await _dispatch(method, params, request);
      return response.change(headers: headers);
    } catch (error) {
      return _xmlResponse(
        _envelope('', code: 0, message: 'Server error: $error'),
        headers: headers,
      );
    }
  }

  bool _authenticate(Map<String, String> params) {
    if (params['u'] != username || username.isEmpty) return false;
    final plain = params['p'];
    if (plain != null) {
      final value = plain.startsWith('enc:') ? _decodeHex(plain.substring(4)) : plain;
      if (value == password) return true;
    }
    final token = params['t'];
    final salt = params['s'];
    if (token != null && salt != null) {
      final expected = md5.convert(utf8.encode('$password$salt')).toString();
      if (token.toLowerCase() == expected) return true;
    }
    return false;
  }

  String? _decodeHex(String hex) {
    try {
      final bytes = <int>[];
      for (var i = 0; i + 1 < hex.length; i += 2) {
        bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
      }
      return utf8.decode(bytes);
    } catch (_) {
      return null;
    }
  }

  Future<Response> _dispatch(
    String method,
    Map<String, String> params,
    Request request,
  ) async {
    switch (method) {
      case 'ping':
        return _xmlResponse(_envelope(''));
      case 'getLicense':
        return _xmlResponse(_envelope('<license valid="true"/>'));
      case 'getMusicFolders':
        return _xmlResponse(
          _envelope('<musicFolders><musicFolder id="1" name="溪音音乐库"/></musicFolders>'),
        );
      case 'getOpenSubsonicExtensions':
        return _xmlResponse(_envelope('<openSubsonicExtensions/>'));
      case 'getIndexes':
        return _xmlResponse(_envelope(_indexesXml(tag: 'indexes', includeLastModified: true)));
      case 'getArtists':
        return _xmlResponse(_envelope(_indexesXml(tag: 'artists')));
      case 'getArtist':
        return _artist(params);
      case 'getAlbum':
        return _album(params);
      case 'getSong':
        return _song(params);
      case 'getAlbumList':
      case 'getAlbumList2':
        return _albumList(params, tag: method == 'getAlbumList' ? 'albumList' : 'albumList2');
      case 'getRandomSongs':
        return _randomSongs(params);
      case 'getSongsByGenre':
        return _songsByGenre(params);
      case 'search':
        return _search(params, tag: 'searchResult', legacy: true);
      case 'search2':
        return _search(params, tag: 'searchResult2');
      case 'search3':
        return _search(params, tag: 'searchResult3');
      case 'getStarred':
        return _starred(tag: 'starred');
      case 'getStarred2':
        return _starred(tag: 'starred2');
      case 'star':
        return _setStar(params, true);
      case 'unstar':
        return _setStar(params, false);
      case 'scrobble':
      case 'setRating':
      case 'setPlayCount':
        return _xmlResponse(_envelope(''));
      case 'getLyrics':
        return _lyrics(params);
      case 'getLyricsBySongId':
        return _structuredLyrics(params);
      case 'stream':
      case 'download':
        return _stream(params, request, download: method == 'download');
      case 'getCoverArt':
        return _coverArt(params);
      case 'getMusicDirectory':
        return _musicDirectory(params);
      case 'getScanStatus':
        return _xmlResponse(_envelope(_scanStatusXml()));
      case 'startScan':
        unawaited(data.requestScan());
        return _xmlResponse(_envelope(_scanStatusXml()));
      case 'getUser':
        return _xmlResponse(_envelope(_userXml()));
      case 'getPlaylists':
        return _xmlResponse(_envelope('<playlists/>'));
      case 'getPlaylist':
        return _xmlResponse(_envelope('<playlist/>'));
      case 'getNowPlaying':
        return _xmlResponse(_envelope('<nowPlaying/>'));
      case 'getPlayQueue':
        return _xmlResponse(_envelope('<playQueue/>'));
      case 'getBookmarks':
        return _xmlResponse(_envelope('<bookmarks/>'));
      case 'getInternetRadioStations':
        return _xmlResponse(_envelope('<internetRadioStations/>'));
      case 'getChatMessages':
        return _xmlResponse(_envelope('<chatMessages/>'));
      case 'getShares':
        return _xmlResponse(_envelope('<shares/>'));
      case 'getPodcasts':
        return _xmlResponse(_envelope('<podcasts/>'));
      case 'getNewestPodcasts':
        return _xmlResponse(_envelope('<newestPodcasts/>'));
      case 'getVideos':
        return _xmlResponse(_envelope('<videos/>'));
      case 'getArtistInfo2':
        return _xmlResponse(_envelope('<artistInfo2/>'));
      case 'getAlbumInfo2':
        return _xmlResponse(_envelope('<albumInfo2/>'));
      case 'getSimilarSongs2':
        return _xmlResponse(_envelope('<similarSongs2/>'));
      case 'getTopSongs':
        return _xmlResponse(_envelope('<topSongs/>'));
      default:
        return _xmlResponse(
          _envelope('', code: 0, message: 'Unsupported method: $method'),
        );
    }
  }

  Response _artist(Map<String, String> params) {
    final artist = data.artistById(params['id'] ?? '');
    if (artist == null) {
      return _xmlResponse(_envelope('', code: 70, message: 'Artist not found'));
    }
    final inner = artist.albums.map((album) => _albumXml(album)).join();
    return _xmlResponse(
      _envelope(
        '<artist${_attrs({
          'id': artist.id,
          'name': artist.displayName,
          'albumCount': artist.albums.length,
          'coverArt': artist.coverPath != null || artist.coverUrl != null
              ? artist.id
              : null,
        })}>$inner</artist>',
      ),
    );
  }

  Response _album(Map<String, String> params) {
    final album = data.albumById(params['id'] ?? '');
    if (album == null) {
      return _xmlResponse(_envelope('', code: 70, message: 'Album not found'));
    }
    return _xmlResponse(
      _envelope(_albumXml(album, includeSongs: true)),
    );
  }

  Response _song(Map<String, String> params) {
    final track = data.trackById(params['id'] ?? '');
    if (track == null) {
      return _xmlResponse(_envelope('', code: 70, message: 'Song not found'));
    }
    return _xmlResponse(_envelope(_songXml(track)));
  }

  Response _albumList(Map<String, String> params, {required String tag}) {
    final type = params['type'] ?? 'newest';
    final size = (int.tryParse(params['size'] ?? '') ?? 10).clamp(1, 500);
    final offset = (int.tryParse(params['offset'] ?? '') ?? 0).clamp(0, 100000);
    final fromYear = int.tryParse(params['fromYear'] ?? '');
    final toYear = int.tryParse(params['toYear'] ?? '');
    final genre = params['genre']?.trim().toLowerCase();

    var albums = data.albums().where((album) {
      if (fromYear != null && (album.year ?? 0) < fromYear) return false;
      if (toYear != null && (album.year ?? 0) > toYear) return false;
      if (genre != null &&
          genre.isNotEmpty &&
          !album.tracks.any((track) => track.genre.toLowerCase().contains(genre))) {
        return false;
      }
      return true;
    }).toList();

    switch (type) {
      case 'random':
        albums.shuffle();
        break;
      case 'alphabeticalByName':
        albums.sort((a, b) => a.displayTitle.toLowerCase().compareTo(
              b.displayTitle.toLowerCase(),
            ));
        break;
      case 'alphabeticalByArtist':
        albums.sort((a, b) {
          final artist = a.displayArtist.toLowerCase().compareTo(
                b.displayArtist.toLowerCase(),
              );
          return artist != 0
              ? artist
              : a.displayTitle.toLowerCase().compareTo(b.displayTitle.toLowerCase());
        });
        break;
      case 'byYear':
        albums.sort((a, b) => (b.year ?? 0).compareTo(a.year ?? 0));
        break;
      case 'newest':
      case 'recent':
      case 'frequent':
      case 'highest':
      default:
        albums.sort((a, b) {
          final aTime = a.tracks
              .map((track) => track.addedAtMs)
              .fold<int>(0, (max, value) => value > max ? value : max);
          final bTime = b.tracks
              .map((track) => track.addedAtMs)
              .fold<int>(0, (max, value) => value > max ? value : max);
          return bTime.compareTo(aTime);
        });
    }
    final page = albums.skip(offset).take(size).map(_albumXml).join();
    return _xmlResponse(_envelope('<$tag>$page</$tag>'));
  }

  Response _randomSongs(Map<String, String> params) {
    final size = (int.tryParse(params['size'] ?? '') ?? 10).clamp(1, 500);
    final genre = params['genre']?.trim().toLowerCase();
    final songs = [...data.songs()]..shuffle();
    final filtered = songs.where((track) {
      if (genre == null || genre.isEmpty) return true;
      return track.genre.toLowerCase().contains(genre);
    }).take(size);
    return _xmlResponse(
      _envelope('<randomSongs>${filtered.map(_songXml).join()}</randomSongs>'),
    );
  }

  Response _songsByGenre(Map<String, String> params) {
    final genre = params['genre']?.trim().toLowerCase() ?? '';
    final count = (int.tryParse(params['count'] ?? '') ?? 50).clamp(1, 500);
    final offset = (int.tryParse(params['offset'] ?? '') ?? 0).clamp(0, 100000);
    final songs = data
        .songs()
        .where((track) => track.genre.toLowerCase().contains(genre))
        .skip(offset)
        .take(count)
        .map(_songXml)
        .join();
    return _xmlResponse(_envelope('<songsByGenre>$songs</songsByGenre>'));
  }

  Response _search(
    Map<String, String> params, {
    required String tag,
    bool legacy = false,
  }) {
    final query = (params['query'] ?? '').trim().toLowerCase();
    final artistCount = (int.tryParse(params['artistCount'] ?? '') ?? 20).clamp(0, 500);
    final albumCount = (int.tryParse(params['albumCount'] ?? '') ?? 20).clamp(0, 500);
    final songCount = (int.tryParse(params['songCount'] ?? '') ?? 50).clamp(0, 500);
    final artists = query.isEmpty
        ? <Artist>[]
        : data
            .artists()
            .where((artist) => artist.displayName.toLowerCase().contains(query))
            .take(artistCount)
            .toList();
    final albums = query.isEmpty
        ? <Album>[]
        : data
            .albums()
            .where((album) =>
                album.displayTitle.toLowerCase().contains(query) ||
                album.displayArtist.toLowerCase().contains(query))
            .take(albumCount)
            .toList();
    final songs = query.isEmpty
        ? <Track>[]
        : data
            .songs()
            .where((track) =>
                track.title.toLowerCase().contains(query) ||
                track.displayArtist.toLowerCase().contains(query) ||
                track.album.toLowerCase().contains(query))
            .take(songCount)
            .toList();
    final inner = StringBuffer()
      ..write(artists.map(_artistXml).join())
      ..write(albums.map(_albumXml).join())
      ..write(songs.map(_songXml).join());
    return _xmlResponse(_envelope('<$tag>$inner</$tag>'));
  }

  Response _starred({required String tag}) {
    final songs = data.songs().where((track) => data.isStarred(track.id)).toList();
    final albumIds = <String>{};
    final artistIds = <String>{};
    for (final track in songs) {
      if (track.albumId != null) albumIds.add(track.albumId!);
      if (track.artistId != null) artistIds.add(track.artistId!);
    }
    final inner = StringBuffer()
      ..write(data.artists().where((a) => artistIds.contains(a.id)).map(_artistXml).join())
      ..write(data.albums().where((a) => albumIds.contains(a.id)).map(_albumXml).join())
      ..write(songs.map(_songXml).join());
    return _xmlResponse(_envelope('<$tag>$inner</$tag>'));
  }

  Response _setStar(Map<String, String> params, bool starred) {
    final id = params['id'];
    if (id != null && id.isNotEmpty) {
      data.setStarred(id, starred);
    }
    return _xmlResponse(_envelope(''));
  }

  Future<Response> _lyrics(Map<String, String> params) async {
    final artist = (params['artist'] ?? '').trim().toLowerCase();
    final title = (params['title'] ?? '').trim().toLowerCase();
    Track? match;
    for (final track in data.songs()) {
      if (track.title.toLowerCase() == title &&
          (artist.isEmpty || track.displayArtist.toLowerCase() == artist)) {
        match = track;
        break;
      }
    }
    if (match == null) {
      return _xmlResponse(_envelope('<lyrics/>'));
    }
    final lyrics = await data.lyricsFor(match);
    if (lyrics == null || lyrics.isEmpty) {
      return _xmlResponse(_envelope('<lyrics/>'));
    }
    final attrs = _attrs({
      'artist': match.displayArtist,
      'title': match.title,
    });
    return _xmlResponse(
      _envelope('<lyrics$attrs>${_esc(lyrics.plainText)}</lyrics>'),
    );
  }

  Future<Response> _structuredLyrics(Map<String, String> params) async {
    final track = data.trackById(params['id'] ?? '');
    if (track == null) {
      return _xmlResponse(_envelope('<lyricsList/>'));
    }
    final lyrics = await data.lyricsFor(track);
    if (lyrics == null || lyrics.isEmpty) {
      return _xmlResponse(_envelope('<lyricsList/>'));
    }
    final attrs = _attrs({
      'synced': lyrics.synced ? 'true' : 'false',
      'lang': 'und',
      'displayArtist': track.displayArtist,
      'displayTitle': track.title,
    });
    final lines = lyrics.lines
        .where((line) => line.text.trim().isNotEmpty)
        .map((line) {
          final start = line.time?.inMilliseconds;
          return '<line${_attrs({
            'start': ?start,
            'translation': ?line.translation,
          })}>${_esc(line.text)}</line>';
        })
        .join();
    return _xmlResponse(
      _envelope('<lyricsList><structuredLyrics$attrs>$lines</structuredLyrics></lyricsList>'),
    );
  }

  Future<Response> _stream(
    Map<String, String> params,
    Request request, {
    required bool download,
  }) async {
    final track = data.trackById(params['id'] ?? '');
    if (track == null || track.path == null) {
      return _xmlResponse(_envelope('', code: 70, message: 'Song not found'));
    }
    final file = File(track.path!);
    if (!await file.exists()) {
      return _xmlResponse(_envelope('', code: 70, message: 'File not found'));
    }
    final length = await file.length();
    final contentType = audioMimeType(track.path!);
    final fileName = _asciiFileName(track.path!);
    final disposition = download
        ? 'attachment; filename="$fileName"'
        : 'inline; filename="$fileName"';
    final baseHeaders = <String, String>{
      'content-type': contentType,
      'accept-ranges': 'bytes',
      'content-disposition': disposition,
      'cache-control': 'no-cache',
    };

    final range = request.headers['range'];
    if (range == null) {
      return Response(
        request.method == 'HEAD' ? 200 : 200,
        body: request.method == 'HEAD' ? null : file.openRead(),
        headers: {
          ...baseHeaders,
          'content-length': '$length',
        },
      );
    }

    final match = RegExp(r'bytes=(\d*)-(\d*)').firstMatch(range);
    if (match == null) {
      return Response(
        416,
        headers: {...baseHeaders, 'content-range': 'bytes */$length'},
      );
    }
    var start = match.group(1)!.isEmpty ? null : int.tryParse(match.group(1)!);
    var end = match.group(2)!.isEmpty ? null : int.tryParse(match.group(2)!);
    if (start == null && end != null) {
      start = length - end;
      end = length - 1;
    }
    start ??= 0;
    end ??= length - 1;
    if (start < 0 || start >= length || end < start) {
      return Response(
        416,
        headers: {...baseHeaders, 'content-range': 'bytes */$length'},
      );
    }
    end = end.clamp(start, length - 1);
    final chunkSize = end - start + 1;
    return Response(
      206,
      body: request.method == 'HEAD' ? null : file.openRead(start, end + 1),
      headers: {
        ...baseHeaders,
        'content-range': 'bytes $start-$end/$length',
        'content-length': '$chunkSize',
      },
    );
  }

  Future<Response> _coverArt(Map<String, String> params) async {
    final id = params['id'] ?? '';
    String? coverPath;
    final track = data.trackById(id);
    if (track != null) {
      coverPath = track.coverPath;
    }
    final album = data.albumById(id);
    if (coverPath == null && album != null) {
      coverPath = album.coverPath;
    }
    final artist = data.artistById(id);
    if (coverPath == null && artist != null) {
      coverPath = artist.coverPath;
    }
    if (coverPath == null) {
      return Response.notFound('No cover');
    }
    final file = File(coverPath);
    if (!await file.exists()) {
      return Response.notFound('No cover');
    }
    final length = await file.length();
    return Response.ok(
      file.openRead(),
      headers: {
        'content-type': imageMimeType(coverPath),
        'content-length': '$length',
        'cache-control': 'public, max-age=86400',
      },
    );
  }

  Response _musicDirectory(Map<String, String> params) {
    final id = params['id'] ?? '';
    final album = data.albumById(id);
    if (album != null) {
      final children = album.tracks.map((track) => _songXml(track, tag: 'child')).join();
      return _xmlResponse(
        _envelope(
          '<directory${_attrs({
            'id': album.id,
            'parent': album.tracks.first.artistId,
            'name': album.displayTitle,
            'starred': null,
          })}>$children</directory>',
        ),
      );
    }
    final artist = data.artistById(id);
    if (artist != null) {
      final children = artist.albums.map((album) => _albumChildXml(album)).join();
      return _xmlResponse(
        _envelope(
          '<directory${_attrs({
            'id': artist.id,
            'parent': '1',
            'name': artist.displayName,
          })}>$children</directory>',
        ),
      );
    }
    return _xmlResponse(_envelope('', code: 70, message: 'Directory not found'));
  }

  String _indexesXml({required String tag, bool includeLastModified = false}) {
    final grouped = <String, List<Artist>>{};
    for (final artist in data.artists()) {
      final name = artist.displayName.trim();
      final first = name.isEmpty
          ? '#'
          : String.fromCharCode(name.runes.first).toUpperCase();
      final key = RegExp(r'[A-Z]').hasMatch(first) ? first : '#';
      grouped.putIfAbsent(key, () => <Artist>[]).add(artist);
    }
    final keys = grouped.keys.toList()..sort();
    final inner = keys.map((key) {
      final artists = grouped[key]!.map(_artistXml).join();
      return '<index name="${_esc(key)}">$artists</index>';
    }).join();
    final attrs = <String, Object?>{
      'ignoredArticles': 'The El La Los Las Le Les',
      if (includeLastModified)
        'lastModified': DateTime.now().millisecondsSinceEpoch,
    };
    return '<$tag${_attrs(attrs)}>$inner</$tag>';
  }

  String _scanStatusXml() {
    final scanning = data.isScanning();
    return '<scanStatus${_attrs({
      'scanning': scanning ? 'true' : 'false',
      'count': data.songs().length,
    })}/>';
  }

  String _userXml() {
    return '<user${_attrs({
      'username': username,
      'email': '',
      'scrobblingEnabled': 'false',
      'adminRole': 'true',
      'settingsRole': 'true',
      'downloadRole': 'true',
      'uploadRole': 'false',
      'playlistRole': 'true',
      'coverArtRole': 'true',
      'commentRole': 'false',
      'podcastRole': 'false',
      'shareRole': 'false',
      'streamRole': 'true',
      'jukeboxRole': 'false',
    })}/>';
  }

  String _songXml(Track track, {String tag = 'song'}) {
    final albumId = track.albumId ?? '';
    final extension = extensionOf(track.path ?? '');
    return '<$tag${_attrs({
      'id': track.id,
      'parent': albumId,
      'isDir': 'false',
      'title': track.title,
      'album': track.displayAlbum,
      'artist': track.displayArtist,
      'track': track.trackNumber > 0 ? track.trackNumber : null,
      'discNumber': track.discNumber > 0 ? track.discNumber : null,
      'year': track.year,
      'genre': track.genre.isEmpty ? null : track.genre,
      'coverArt': albumId.isEmpty ? null : albumId,
      'size': track.size,
      'contentType': track.path == null ? null : audioMimeType(track.path!),
      'suffix': extension.isEmpty ? null : extension,
      'duration': track.duration.inSeconds,
      'bitRate': track.bitrate,
      'path': track.path,
      'albumId': albumId.isEmpty ? null : albumId,
      'artistId': track.artistId,
      'type': 'music',
      'isVideo': 'false',
      'created': _isoTime(track.addedAtMs),
      'starred': data.isStarred(track.id) ? _isoTime(track.addedAtMs) : null,
    })}/>';
  }

  String _albumXml(Album album, {bool includeSongs = false}) {
    final created = album.tracks
        .map((track) => track.addedAtMs)
        .fold<int>(0, (max, value) => value > max ? value : max);
    final inner = includeSongs ? album.tracks.map(_songXml).join() : '';
    return '<album${_attrs({
      'id': album.id,
      'name': album.displayTitle,
      'artist': album.displayArtist,
      'artistId': album.artistId,
      'coverArt': album.coverPath != null || album.coverUrl != null ? album.id : null,
      'songCount': album.songCount,
      'duration': album.duration.inSeconds,
      'playCount': 0,
      'created': _isoTime(created),
      'year': album.year,
      'genre': album.tracks.first.genre.isEmpty ? null : album.tracks.first.genre,
    })}${includeSongs ? '>$inner</album>' : '/>'}';
  }

  String _albumChildXml(Album album) {
    return '<child${_attrs({
      'id': album.id,
      'parent': album.artistId,
      'isDir': 'true',
      'title': album.displayTitle,
      'album': album.displayTitle,
      'artist': album.displayArtist,
      'coverArt': album.id,
      'songCount': album.songCount,
      'duration': album.duration.inSeconds,
      'created': _isoTime(album.tracks.first.addedAtMs),
      'year': album.year,
    })}/>';
  }

  String _artistXml(Artist artist) {
    return '<artist${_attrs({
      'id': artist.id,
      'name': artist.displayName,
      'albumCount': artist.albums.length,
      'coverArt': artist.coverPath != null || artist.coverUrl != null ? artist.id : null,
    })}/>';
  }

  String _envelope(String inner, {int? code, String? message}) {
    final failed = code != null;
    final attrs = <String, Object?>{
      'status': failed ? 'failed' : 'ok',
      if (failed) 'code': code,
      if (failed) 'message': message,
      'version': '1.16.1',
      'type': 'rill',
      'serverVersion': '1.0.0',
    };
    return '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<subsonic-response xmlns="http://subsonic.org/restapi"${_attrs(attrs)}>$inner</subsonic-response>';
  }

  Response _xmlResponse(String body, {Map<String, String>? headers}) {
    return Response.ok(
      body,
      headers: {
        ...?headers,
        'content-type': 'application/xml; charset=utf-8',
      },
    );
  }

  String _attrs(Map<String, Object?> attributes) {
    final buffer = StringBuffer();
    for (final entry in attributes.entries) {
      final value = entry.value;
      if (value == null) continue;
      buffer.write(' ${entry.key}="${_esc('$value')}"');
    }
    return buffer.toString();
  }

  String _esc(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  String _isoTime(int milliseconds) {
    if (milliseconds <= 0) return DateTime.now().toUtc().toIso8601String();
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true)
        .toIso8601String();
  }

  String _asciiFileName(String path) {
    final name = path.split(RegExp(r'[/\\]')).last;
    final ascii = name.replaceAll(RegExp(r'[^\x20-\x7E]'), '_');
    return ascii.isEmpty ? 'track' : ascii.replaceAll('"', '');
  }

  String _statusPage() {
    final songs = data.songs().length;
    final albums = data.albums().length;
    final serving = isRunning ? '正在运行' : '未启动';
    return '''<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>溪音 Rill · 音乐服务</title>
<style>
  :root { color-scheme: light; --paper:#f6f5f1; --surface:#fff; --ink:#1e1e1c; --muted:#78766e; --line:#e4e2da; --moss:#4f6b5d; }
  * { box-sizing:border-box; }
  body { margin:0; min-height:100vh; background:var(--paper); color:var(--ink); font:15px/1.65 -apple-system,BlinkMacSystemFont,"Segoe UI","PingFang SC","Microsoft YaHei",sans-serif; display:flex; align-items:center; justify-content:center; padding:32px; }
  main { width:min(680px,100%); background:var(--surface); border:1px solid var(--line); border-radius:18px; padding:40px; }
  .mark { width:44px; height:44px; border-radius:14px; background:var(--moss); color:#f8faf7; display:flex; align-items:center; justify-content:center; font-size:22px; margin-bottom:24px; }
  h1 { font-size:28px; letter-spacing:-0.5px; margin:0 0 6px; font-weight:650; }
  .sub { color:var(--muted); margin:0 0 28px; }
  .grid { display:grid; grid-template-columns:repeat(3,1fr); gap:10px; margin:24px 0; }
  .stat { border:1px solid var(--line); border-radius:12px; padding:14px; }
  .stat b { display:block; font-size:20px; font-weight:650; }
  .stat span { color:var(--muted); font-size:12px; }
  code { background:#efeee8; padding:2px 6px; border-radius:5px; font-size:13px; }
  table { width:100%; border-collapse:collapse; margin:8px 0 20px; }
  td { padding:7px 0; border-bottom:1px solid var(--line); font-size:14px; }
  td:first-child { color:var(--muted); width:92px; }
  .hint { color:var(--muted); font-size:13px; border-top:1px solid var(--line); padding-top:18px; margin-top:24px; }
</style>
</head>
<body>
<main>
  <div class="mark">溪</div>
  <h1>溪音 Rill</h1>
  <p class="sub">一个安静运行在你自己设备上的音乐流媒体服务。</p>
  <div class="grid">
    <div class="stat"><b>$songs</b><span>首歌曲</span></div>
    <div class="stat"><b>$albums</b><span>张专辑</span></div>
    <div class="stat"><b>$serving</b><span>服务状态</span></div>
  </div>
  <table>
    <tr><td>服务地址</td><td><code>${_esc(_baseUrl ?? 'http://127.0.0.1:$port')}</code></td></tr>
    <tr><td>用户名</td><td><code>${_esc(username)}</code></td></tr>
    <tr><td>协议</td><td>Subsonic / OpenSubsonic</td></tr>
  </table>
  <p class="hint">在 Feishin、Sonixd、Symfonium、Amperfy 等 Subsonic 客户端中填入上方地址、用户名和密码即可连接。播放时请保持溪音客户端运行。此页面仅用于确认服务状态。</p>
</main>
</body>
</html>''';
  }
}
