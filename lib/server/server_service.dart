import 'package:flutter/foundation.dart';
import 'package:rill/data/services/lyrics_service.dart';
import 'package:rill/server/subsonic_server.dart';
import 'package:rill/state/library_controller.dart';
import 'package:rill/state/settings_controller.dart';

/// Owns the optional Subsonic-compatible LAN server and keeps it in sync with
/// the app's settings and live library.
class ServerService extends ChangeNotifier {
  ServerService({
    required SettingsController settings,
    required LibraryController library,
    required LyricsService lyrics,
  })  : _settings = settings,
        _library = library,
        _lyrics = lyrics;

  final SettingsController _settings;
  final LibraryController _library;
  final LyricsService _lyrics;

  SubsonicServer? _server;
  bool _starting = false;
  String? _error;

  bool get isRunning => _server?.isRunning ?? false;
  bool get isStarting => _starting;
  bool get enabled => _settings.serverEnabled;
  String? get error => _error;
  String? get baseUrl => _server?.baseUrl;
  int get port => _server?.port ?? _settings.serverPort;
  String get username => _settings.serverUsername;
  String get password => _settings.serverPassword;

  String get localUrl => 'http://127.0.0.1:$port';

  SubsonicDataSource get _dataSource => SubsonicDataSource(
        songs: () => _library.songs,
        albums: () => _library.albums,
        artists: () => _library.artists,
        trackById: _library.trackById,
        albumById: _library.albumById,
        artistById: _library.artistById,
        lyricsFor: _lyrics.getLyrics,
        isStarred: _library.isStarred,
        setStarred: _library.setStar,
        isScanning: () => _library.isScanning,
        requestScan: _library.scan,
      );

  Future<void> setEnabled(bool value) async {
    await _settings.setServerEnabled(value);
    if (value) {
      await start();
    } else {
      await stop();
    }
  }

  Future<void> start() async {
    if (_starting || isRunning) return;
    _starting = true;
    _error = null;
    notifyListeners();
    final server = SubsonicServer(
      data: _dataSource,
      username: _settings.serverUsername,
      password: _settings.serverPassword,
      port: _settings.serverPort,
    );
    try {
      await server.start();
      _server = server;
      _error = null;
    } catch (error) {
      _error = _describeError(error);
      _server = null;
    } finally {
      _starting = false;
      notifyListeners();
    }
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    _error = null;
    notifyListeners();
    await server?.stop();
  }

  Future<void> restart() async {
    await stop();
    if (_settings.serverEnabled) {
      await start();
    }
  }

  /// Called once after the app starts. It is safe if the server is disabled.
  Future<void> autoStart() async {
    if (!_settings.serverEnabled) return;
    await start();
  }

  String _describeError(Object error) {
    final text = error.toString();
    if (text.contains('SocketException') ||
        text.contains('address already in use') ||
        text.contains('bind')) {
      return '端口 ${_settings.serverPort} 无法使用，可能已被其他程序占用';
    }
    return '服务器启动失败：$text';
  }
}
