import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track.dart';

/// Small local play history used by 最近播放. Scrobbling is a server concern.
class PlayHistoryService extends ChangeNotifier {
  PlayHistoryService(this._prefs);

  static const _key = 'play_history_v1';
  static const _max = 120;
  final SharedPreferences _prefs;

  List<Track> get recent {
    final raw = _prefs.getString(_key);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((item) => Track.fromJson(item.cast<String, dynamic>()))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> record(Track track, {String? localPath}) async {
    final list = [...recent]..removeWhere((item) => item.id == track.id);
    list.insert(0, track.copyWith(path: localPath));
    if (list.length > _max) list.removeRange(_max, list.length);
    await _prefs.setString(_key, jsonEncode(list.map((item) => item.toJson()).toList()));
    notifyListeners();
  }

  Future<void> clear() async {
    await _prefs.remove(_key);
    notifyListeners();
  }
}
