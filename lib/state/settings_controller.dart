import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rill/core/utils/platform.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsController extends ChangeNotifier {
  SettingsController._(this._prefs);

  final SharedPreferences _prefs;

  static const _kTheme = 'theme_mode';
  static const _kFolders = 'library_folders';
  static const _kServerEnabled = 'server_enabled';
  static const _kServerPort = 'server_port';
  static const _kServerUser = 'server_username';
  static const _kServerPassword = 'server_password';
  static const _kLrclib = 'lyrics_lrclib';
  static const _kNetEase = 'lyrics_netease';
  static const _kLyricsOvh = 'lyrics_ovh';
  static const _kAudius = 'online_audius';
  static const _kItunes = 'online_itunes';
  static const _kArchive = 'online_archive';
  static const _kJamendo = 'online_jamendo';
  static const _kJamendoId = 'jamendo_client_id';
  static const _kVolume = 'player_volume';
  static const _kScanOnLaunch = 'scan_on_launch';
  static const _kLastScan = 'last_scan_at';

  static Future<SettingsController> load() async {
    final prefs = await SharedPreferences.getInstance();
    final controller = SettingsController._(prefs);
    if (!prefs.containsKey('initialized')) {
      await prefs.setBool('initialized', true);
      await prefs.setString(_kServerPassword, _randomPassword());
      if (!Platform.isAndroid) {
        final dir = defaultMusicDirectory();
        if (dir != null && Directory(dir).existsSync()) {
          await prefs.setStringList(_kFolders, <String>[dir]);
        }
      }
    }
    return controller;
  }

  static String _randomPassword() {
    const chars =
        'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return List.generate(12, (_) => chars[random.nextInt(chars.length)]).join();
  }

  ThemeMode get themeMode {
    switch (_prefs.getString(_kTheme) ?? 'system') {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(_kTheme, mode.name);
    notifyListeners();
  }

  List<String> get libraryFolders =>
      List.unmodifiable(_prefs.getStringList(_kFolders) ?? const <String>[]);

  Future<void> addLibraryFolder(String path) async {
    final clean = path.trim();
    if (clean.isEmpty) return;
    final folders = [...libraryFolders];
    if (folders.any((item) => item.toLowerCase() == clean.toLowerCase())) {
      return;
    }
    folders.add(clean);
    await _prefs.setStringList(_kFolders, folders);
    notifyListeners();
  }

  Future<void> removeLibraryFolder(String path) async {
    final folders = [...libraryFolders]..remove(path);
    await _prefs.setStringList(_kFolders, folders);
    notifyListeners();
  }

  bool get serverEnabled => _prefs.getBool(_kServerEnabled) ?? false;

  Future<void> setServerEnabled(bool value) async {
    await _prefs.setBool(_kServerEnabled, value);
    notifyListeners();
  }

  int get serverPort => _prefs.getInt(_kServerPort) ?? 4533;

  Future<void> setServerPort(int value) async {
    if (value < 1024 || value > 65535) return;
    await _prefs.setInt(_kServerPort, value);
    notifyListeners();
  }

  String get serverUsername => _prefs.getString(_kServerUser) ?? 'rill';

  Future<void> setServerUsername(String value) async {
    final clean = value.trim();
    if (clean.isEmpty) return;
    await _prefs.setString(_kServerUser, clean);
    notifyListeners();
  }

  String get serverPassword {
    final password = _prefs.getString(_kServerPassword);
    if (password != null && password.isNotEmpty) return password;
    final generated = _randomPassword();
    _prefs.setString(_kServerPassword, generated);
    return generated;
  }

  Future<void> setServerPassword(String value) async {
    final clean = value.trim();
    if (clean.length < 4) return;
    await _prefs.setString(_kServerPassword, clean);
    notifyListeners();
  }

  bool get lyricsLrclib => _prefs.getBool(_kLrclib) ?? true;

  bool get lyricsNetEase => _prefs.getBool(_kNetEase) ?? true;

  bool get lyricsOvh => _prefs.getBool(_kLyricsOvh) ?? true;

  Future<void> setLyricsProvider(String key, bool value) async {
    final storageKey = switch (key) {
      'lrclib' => _kLrclib,
      'netease' => _kNetEase,
      'ovh' => _kLyricsOvh,
      _ => null,
    };
    if (storageKey == null) return;
    await _prefs.setBool(storageKey, value);
    notifyListeners();
  }

  bool get onlineAudius => _prefs.getBool(_kAudius) ?? true;

  bool get onlineItunes => _prefs.getBool(_kItunes) ?? true;

  bool get onlineArchive => _prefs.getBool(_kArchive) ?? true;

  bool get onlineJamendo => _prefs.getBool(_kJamendo) ?? false;

  String get jamendoClientId => _prefs.getString(_kJamendoId) ?? '';

  Future<void> setOnlineProvider(String key, bool value) async {
    final storageKey = switch (key) {
      'audius' => _kAudius,
      'itunes' => _kItunes,
      'archive' => _kArchive,
      'jamendo' => _kJamendo,
      _ => null,
    };
    if (storageKey == null) return;
    await _prefs.setBool(storageKey, value);
    notifyListeners();
  }

  Future<void> setJamendoClientId(String value) async {
    await _prefs.setString(_kJamendoId, value.trim());
    notifyListeners();
  }

  double get volume => (_prefs.getDouble(_kVolume) ?? 0.8).clamp(0.0, 1.0);

  Future<void> setVolume(double value) async {
    await _prefs.setDouble(_kVolume, value.clamp(0.0, 1.0));
    notifyListeners();
  }

  bool get scanOnLaunch => _prefs.getBool(_kScanOnLaunch) ?? true;

  Future<void> setScanOnLaunch(bool value) async {
    await _prefs.setBool(_kScanOnLaunch, value);
    notifyListeners();
  }

  int get lastScanAtMs => _prefs.getInt(_kLastScan) ?? 0;

  Future<void> markScanned() async {
    await _prefs.setInt(_kLastScan, DateTime.now().millisecondsSinceEpoch);
    notifyListeners();
  }
}
