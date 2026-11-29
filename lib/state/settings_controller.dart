import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsController extends ChangeNotifier {
  SettingsController._(this._prefs);

  final SharedPreferences _prefs;

  static const _kTheme = 'theme_mode_beta';
  static const _kLrclib = 'lyrics_lrclib';
  static const _kNetEase = 'lyrics_netease';
  static const _kLyricsOvh = 'lyrics_ovh';
  static const _kVolume = 'player_volume';
  static const _kCacheEnabled = 'stream_cache_enabled';
  static const _kCacheLimit = 'stream_cache_limit_mb';

  static Future<SettingsController> load() async {
    final prefs = await SharedPreferences.getInstance();
    return SettingsController._(prefs);
  }

  ThemeMode get themeMode {
    switch (_prefs.getString(_kTheme) ?? 'light') {
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.light;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(_kTheme, mode.name);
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

  double get volume => (_prefs.getDouble(_kVolume) ?? 0.8).clamp(0.0, 1.0);

  Future<void> setVolume(double value) async {
    await _prefs.setDouble(_kVolume, value.clamp(0.0, 1.0));
    notifyListeners();
  }

  bool get streamCacheEnabled => _prefs.getBool(_kCacheEnabled) ?? true;

  Future<void> setStreamCacheEnabled(bool value) async {
    await _prefs.setBool(_kCacheEnabled, value);
    notifyListeners();
  }

  int get streamCacheLimitMb => (_prefs.getInt(_kCacheLimit) ?? 1024)
      .clamp(128, 8192);

  Future<void> setStreamCacheLimitMb(int value) async {
    await _prefs.setInt(_kCacheLimit, value.clamp(128, 8192));
    notifyListeners();
  }
}
