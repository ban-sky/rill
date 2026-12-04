import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/track.dart';
import '../data/remote/remote_media.dart';
import '../data/remote/remote_server.dart';
import '../data/remote/subsonic_client.dart';

/// Owns the active media server plus all library caches.
///
/// Everything is loaded lazily so a large Navidrome library does not block
/// startup; the UI calls [refresh], [ensureSongs] and [loadPlaylists] as needed.
class RemoteLibraryController extends ChangeNotifier {
  RemoteLibraryController(this._prefs);

  static const _serversKey = 'remote_servers_v1';
  static const _activeKey = 'remote_active_server_v1';

  final SharedPreferences _prefs;

  List<RemoteServer> _servers = const [];
  RemoteServer? _active;
  SubsonicClient? _client;

  List<RemoteAlbum> _albums = const [];
  List<RemoteArtist> _artists = const [];
  List<Track> _songs = const [];
  List<RemotePlaylist> _playlists = const [];
  List<Track> _starredSongs = const [];
  List<RemoteAlbum> _starredAlbums = const [];
  List<RemoteArtist> _starredArtists = const [];

  final Map<String, RemoteAlbumDetail> _albumCache = {};
  final Map<String, RemoteArtistDetail> _artistCache = {};
  final Map<String, RemotePlaylistDetail> _playlistCache = {};

  bool _loading = false;
  bool _songsLoading = false;
  bool _playlistsLoading = false;
  String? _error;
  int _generation = 0;
  int _songsGeneration = 0;

  List<RemoteServer> get servers => List.unmodifiable(_servers);
  RemoteServer? get active => _active;
  bool get hasServers => _servers.isNotEmpty;
  bool get loading => _loading;
  bool get songsLoading => _songsLoading;
  bool get playlistsLoading => _playlistsLoading;
  String? get error => _error;
  List<RemoteAlbum> get albums => List.unmodifiable(_albums);
  List<RemoteArtist> get artists => List.unmodifiable(_artists);
  List<Track> get songs => List.unmodifiable(_songs);
  List<RemotePlaylist> get playlists => List.unmodifiable(_playlists);
  List<Track> get starredSongs => List.unmodifiable(_starredSongs);
  List<RemoteAlbum> get starredAlbums => List.unmodifiable(_starredAlbums);
  List<RemoteArtist> get starredArtists => List.unmodifiable(_starredArtists);

  List<RemoteAlbum> get recentAlbums {
    final sorted = [..._albums];
    sorted.sort((a, b) => (b.year ?? 0).compareTo(a.year ?? 0));
    return sorted.take(12).toList();
  }

  List<Track> get recentSongs {
    final sorted = [..._songs];
    sorted.sort((a, b) => b.addedAtMs.compareTo(a.addedAtMs));
    return sorted.take(16).toList();
  }

  SubsonicClient? get client {
    final server = _active;
    if (server == null) return null;
    return _client ??= SubsonicClient(server);
  }

  bool isStarred(Track track) {
    return _starredSongs.any((item) => item.id == track.id);
  }

  bool isAlbumStarred(RemoteAlbum album) {
    return _starredAlbums.any((item) => item.id == album.id);
  }

  bool isArtistStarred(RemoteArtist artist) {
    return _starredArtists.any((item) => item.id == artist.id);
  }

  Future<void> load() async {
    final raw = _prefs.getString(_serversKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _servers = decoded
              .whereType<Map>()
              .map((item) => RemoteServer.fromJson(item.cast<String, dynamic>()))
              .where((server) => server.id.isNotEmpty && server.baseUrl.isNotEmpty)
              .toList();
        }
      } catch (_) {
        _servers = const [];
      }
    }

    final activeId = _prefs.getString(_activeKey);
    _active = _servers.where((server) => server.id == activeId).firstOrNull;
    if (_active == null && _servers.isNotEmpty) _active = _servers.first;
    _client = _active == null ? null : SubsonicClient(_active!);

    notifyListeners();
    if (_active != null) unawaited(refresh());
  }

  Future<void> addServer(RemoteServer server) async {
    final probe = SubsonicClient(server);
    await probe.ping();
    _servers = [
      ..._servers.where((item) => item.id != server.id),
      server,
    ];
    _active = server;
    _client = SubsonicClient(server);
    _resetCaches();
    await _persist();
    notifyListeners();
    unawaited(refresh());
  }

  Future<void> removeServer(String id) async {
    _servers = _servers.where((server) => server.id != id).toList();
    if (_active?.id == id) {
      _active = _servers.isEmpty ? null : _servers.first;
      _client = _active == null ? null : SubsonicClient(_active!);
      _resetCaches();
    }
    await _persist();
    notifyListeners();
    if (_active != null) unawaited(refresh());
  }

  Future<void> selectServer(String id) async {
    final server = _servers.where((item) => item.id == id).firstOrNull;
    if (server == null || server.id == _active?.id) return;
    _active = server;
    _client = SubsonicClient(server);
    _resetCaches();
    await _persist();
    notifyListeners();
    unawaited(refresh());
  }

  Future<void> refresh({bool includeSongs = false}) async {
    final api = client;
    if (api == null) return;
    final generation = ++_generation;
    _loading = true;
    _error = null;
    notifyListeners();

    final errors = <String>[];
    try {
      final albums = await api.getAlbumList2(size: 80);
      if (generation != _generation) return;
      _albums = albums;
    } catch (error) {
      errors.add(_friendly(error));
    }

    try {
      final artists = await api.getArtists();
      if (generation != _generation) return;
      _artists = artists;
    } catch (error) {
      errors.add(_friendly(error));
    }

    try {
      final playlists = await api.getPlaylists();
      if (generation != _generation) return;
      _playlists = playlists;
    } catch (error) {
      errors.add(_friendly(error));
    }

    try {
      final starred = await api.getStarred2();
      if (generation != _generation) return;
      _starredSongs = starred.songs;
      _starredAlbums = starred.albums;
      _starredArtists = starred.artists;
    } catch (error) {
      errors.add(_friendly(error));
    }

    if (generation == _generation) {
      _loading = false;
      _error = errors.isEmpty ? null : errors.first;
      notifyListeners();
    }
    if (includeSongs) unawaited(ensureSongs());
  }

  Future<void> ensureSongs({bool force = false}) async {
    final api = client;
    if (api == null) return;
    if (_songs.isNotEmpty && !force) return;
    if (_songsLoading && !force) return;
    final generation = ++_songsGeneration;
    _songsLoading = true;
    notifyListeners();
    try {
      final songs = await api.getAllSongs();
      if (generation != _songsGeneration) return;
      _songs = songs;
    } catch (error) {
      if (generation != _songsGeneration) return;
      _error = _friendly(error);
    } finally {
      if (generation == _songsGeneration) {
        _songsLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadPlaylists() async {
    final api = client;
    if (api == null) return;
    _playlistsLoading = true;
    notifyListeners();
    try {
      _playlists = await api.getPlaylists();
      _error = null;
    } catch (error) {
      _error = _friendly(error);
    } finally {
      _playlistsLoading = false;
      notifyListeners();
    }
  }

  Future<RemoteAlbumDetail> loadAlbum(String albumId) async {
    final cached = _albumCache[albumId];
    if (cached != null) return cached;
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    final detail = await api.getAlbum(albumId);
    _albumCache[albumId] = detail;
    return detail;
  }

  Future<RemoteArtistDetail> loadArtist(String artistId) async {
    final cached = _artistCache[artistId];
    if (cached != null) return cached;
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    final detail = await api.getArtist(artistId);
    _artistCache[artistId] = detail;
    return detail;
  }

  Future<RemotePlaylistDetail> loadPlaylist(String playlistId) async {
    final cached = _playlistCache[playlistId];
    if (cached != null) return cached;
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    final detail = await api.getPlaylist(playlistId);
    _playlistCache[playlistId] = detail;
    return detail;
  }

  Future<RemoteSearchResult> search(String query) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    return api.search3(query);
  }

  Future<List<Track>> randomSongs({int size = 50}) async {
    final api = client;
    if (api == null) return const [];
    return api.getRandomSongs(size: size);
  }

  Future<void> createPlaylist(String name, {List<Track> tracks = const []}) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    await api.createPlaylist(name: name, tracks: tracks);
    await loadPlaylists();
  }

  Future<void> addToPlaylist(RemotePlaylist playlist, Track track) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    await api.updatePlaylist(playlist.id, add: [track]);
    _playlistCache.remove(playlist.id);
    await loadPlaylists();
  }

  Future<void> deletePlaylist(RemotePlaylist playlist) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    await api.deletePlaylist(playlist.id);
    _playlistCache.remove(playlist.id);
    _playlists = _playlists.where((item) => item.id != playlist.id).toList();
    notifyListeners();
  }

  Future<void> renamePlaylist(RemotePlaylist playlist, String name) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    await api.updatePlaylist(playlist.id, name: name);
    _playlistCache.remove(playlist.id);
    await loadPlaylists();
  }

  Future<void> scrobble(Track track) async {
    final client = this.client;
    if (client == null || track.remoteId == null) return;
    try {
      await client.scrobble(track);
    } catch (_) {}
  }

  Future<void> toggleStar(Track track) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    final next = !isStarred(track);
    if (next) {
      _starredSongs = [..._starredSongs, track.copyWith(starred: true)];
    } else {
      _starredSongs =
          _starredSongs.where((item) => item.id != track.id).toList();
    }
    _songs = _songs
        .map((item) =>
            item.id == track.id ? item.copyWith(starred: next) : item)
        .toList();
    notifyListeners();
    try {
      await api.setStar(track, starred: next);
    } catch (_) {
      if (next) {
        _starredSongs =
            _starredSongs.where((item) => item.id != track.id).toList();
      } else {
        _starredSongs = [..._starredSongs, track.copyWith(starred: true)];
      }
      _songs = _songs
          .map((item) =>
              item.id == track.id ? item.copyWith(starred: !next) : item)
          .toList();
      notifyListeners();
      rethrow;
    }
  }

  Uri? coverUri(String? coverArtId, {int size = 600}) {
    if (coverArtId == null || coverArtId.isEmpty) return null;
    return client?.coverUri(coverArtId, size: size);
  }

  Future<void> toggleAlbumStar(RemoteAlbum album) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    final next = !isAlbumStarred(album);
    if (next) {
      _starredAlbums = [..._starredAlbums, album];
    } else {
      _starredAlbums =
          _starredAlbums.where((item) => item.id != album.id).toList();
    }
    _albums = _albums
        .map((item) => item.id == album.id
            ? item.copyWith(starred: next)
            : item)
        .toList();
    notifyListeners();
    try {
      await api.setAlbumStar(album, starred: next);
    } catch (_) {
      if (next) {
        _starredAlbums =
            _starredAlbums.where((item) => item.id != album.id).toList();
      } else {
        _starredAlbums = [..._starredAlbums, album];
      }
      _albums = _albums
          .map((item) => item.id == album.id
              ? item.copyWith(starred: !next)
              : item)
          .toList();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> toggleArtistStar(RemoteArtist artist) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    final next = !isArtistStarred(artist);
    if (next) {
      _starredArtists = [..._starredArtists, artist];
    } else {
      _starredArtists =
          _starredArtists.where((item) => item.id != artist.id).toList();
    }
    notifyListeners();
    try {
      await api.setArtistStar(artist, starred: next);
    } catch (_) {
      if (next) {
        _starredArtists =
            _starredArtists.where((item) => item.id != artist.id).toList();
      } else {
        _starredArtists = [..._starredArtists, artist];
      }
      notifyListeners();
      rethrow;
    }
  }

  Future<void> removeFromPlaylist(
    RemotePlaylist playlist,
    int index,
  ) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    await api.updatePlaylist(playlist.id, removeIndexes: [index]);
    _playlistCache.remove(playlist.id);
    notifyListeners();
  }

  void clearCache() {
    _albumCache.clear();
    _artistCache.clear();
    _playlistCache.clear();
  }

  void _resetCaches() {
    _albums = const [];
    _artists = const [];
    _songs = const [];
    _playlists = const [];
    _starredSongs = const [];
    _starredAlbums = const [];
    _starredArtists = const [];
    clearCache();
    _error = null;
    _loading = false;
    _songsLoading = false;
    _playlistsLoading = false;
  }

  Future<void> _persist() async {
    await _prefs.setString(
      _serversKey,
      jsonEncode(_servers.map((server) => server.toJson()).toList()),
    );
    final active = _active;
    if (active == null) {
      await _prefs.remove(_activeKey);
    } else {
      await _prefs.setString(_activeKey, active.id);
    }
  }

  String _friendly(Object error) {
    if (error is SubsonicException) return error.message;
    return '连接服务器失败：$error';
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
