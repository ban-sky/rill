import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/remote/remote_media.dart';
import '../data/remote/remote_server.dart';
import '../data/remote/subsonic_client.dart';

class RemoteLibraryController extends ChangeNotifier {
  RemoteLibraryController(this._prefs);

  static const _serversKey = 'remote_servers_v1';
  static const _activeKey = 'remote_active_server_v1';

  final SharedPreferences _prefs;

  List<RemoteServer> _servers = const [];
  RemoteServer? _active;
  SubsonicClient? _client;
  List<RemoteAlbum> _albums = const [];
  bool _loading = false;
  String? _error;
  int _refreshGeneration = 0;

  List<RemoteServer> get servers => List.unmodifiable(_servers);
  RemoteServer? get active => _active;
  bool get hasServers => _servers.isNotEmpty;
  bool get loading => _loading;
  String? get error => _error;
  List<RemoteAlbum> get albums => List.unmodifiable(_albums);

  SubsonicClient? get client {
    final server = _active;
    if (server == null) return null;
    return _client ??= SubsonicClient(server);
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

    if (_active != null) unawaited(refresh());
    notifyListeners();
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
    _albums = const [];
    _error = null;
    await _persist();
    notifyListeners();
    unawaited(refresh());
  }

  Future<void> removeServer(String id) async {
    _servers = _servers.where((server) => server.id != id).toList();
    if (_active?.id == id) {
      _active = _servers.isEmpty ? null : _servers.first;
      _client = _active == null ? null : SubsonicClient(_active!);
      _albums = const [];
      _error = null;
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
    _albums = const [];
    _error = null;
    await _persist();
    notifyListeners();
    unawaited(refresh());
  }

  Future<void> refresh() async {
    final api = client;
    if (api == null) return;
    final generation = ++_refreshGeneration;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final albums = await api.getAlbumList2(size: 60);
      if (generation != _refreshGeneration) return;
      _albums = albums;
    } catch (error) {
      if (generation != _refreshGeneration) return;
      _error = _friendly(error);
    } finally {
      if (generation == _refreshGeneration) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<RemoteAlbumDetail> loadAlbum(String albumId) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    return api.getAlbum(albumId);
  }

  Future<RemoteSearchResult> search(String query) async {
    final api = client;
    if (api == null) throw const SubsonicException(0, '还没有连接媒体服务器');
    return api.search3(query);
  }

  Uri? coverUri(String? coverArtId, {int size = 600}) {
    if (coverArtId == null || coverArtId.isEmpty) return null;
    return client?.coverUri(coverArtId, size: size);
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

