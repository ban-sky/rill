import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:rill/data/models/album.dart';
import 'package:rill/data/models/artist.dart';
import 'package:rill/data/models/ids.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/data/repositories/library_store.dart';
import 'package:rill/data/scanner/library_scanner.dart';
import 'package:rill/state/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LibraryController extends ChangeNotifier {
  LibraryController({
    required SettingsController settings,
    required LibraryStore store,
    required LibraryScanner scanner,
  })  : _settings = settings,
        _store = store,
        _scanner = scanner;

  final SettingsController _settings;
  final LibraryStore _store;
  final LibraryScanner _scanner;

  static const _starredPrefsKey = 'starred_track_ids';

  List<Track> _tracks = const [];
  Map<String, Track> _byId = const {};
  List<Album> _albums = const [];
  List<Artist> _artists = const [];
  final Set<String> _starred = <String>{};
  SharedPreferences? _prefs;
  bool _loading = true;
  bool _scanning = false;
  bool _cancelRequested = false;
  ScanProgress? _progress;
  String? _error;
  int _lastScanAtMs = 0;

  List<Track> get tracks => _tracks;
  List<Album> get albums => _albums;
  List<Artist> get artists => _artists;
  bool get isLoading => _loading;
  bool get isScanning => _scanning;
  ScanProgress? get progress => _progress;
  String? get error => _error;
  int get lastScanAtMs => _lastScanAtMs;

  List<Track> get songs {
    final list = [..._tracks];
    list.sort((a, b) {
      final artist = a.displayArtist.toLowerCase().compareTo(
            b.displayArtist.toLowerCase(),
          );
      if (artist != 0) return artist;
      final album = a.album.toLowerCase().compareTo(b.album.toLowerCase());
      if (album != 0) return album;
      final disc = a.discNumber.compareTo(b.discNumber);
      if (disc != 0) return disc;
      final track = a.trackNumber.compareTo(b.trackNumber);
      if (track != 0) return track;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return list;
  }

  List<Track> get recentTracks {
    final list = [..._tracks]
      ..sort((a, b) => b.addedAtMs.compareTo(a.addedAtMs));
    return list.take(24).toList(growable: false);
  }

  Duration get totalDuration => _tracks.fold(
        Duration.zero,
        (sum, track) => sum + track.duration,
      );

  int get totalBytes =>
      _tracks.fold(0, (sum, track) => sum + (track.size ?? 0));

  Track? trackById(String id) => _byId[id];

  Album? albumById(String id) {
    for (final album in _albums) {
      if (album.id == id) return album;
    }
    return null;
  }

  Artist? artistById(String id) {
    for (final artist in _artists) {
      if (artist.id == id) return artist;
    }
    return null;
  }

  bool isStarred(String id) => _starred.contains(id);

  void toggleStar(String id) {
    if (!_starred.add(id)) _starred.remove(id);
    _persistStars();
    notifyListeners();
  }

  void setStar(String id, bool starred) {
    if (starred) {
      if (_starred.add(id)) {
        _persistStars();
        notifyListeners();
      }
    } else if (_starred.remove(id)) {
      _persistStars();
      notifyListeners();
    }
  }

  Future<void> load() async {
    _loading = true;
    _prefs = await SharedPreferences.getInstance();
    _starred
      ..clear()
      ..addAll(_prefs?.getStringList(_starredPrefsKey) ?? const []);
    final snapshot = await _store.load();
    if (snapshot != null) {
      _tracks = snapshot.tracks;
      _lastScanAtMs = snapshot.savedAtMs;
    }
    _rebuild();
    _loading = false;
    notifyListeners();
  }

  Future<void> scan({bool force = true}) async {
    if (_scanning) return;
    if (_settings.libraryFolders.isEmpty) {
      _error = '还没有添加音乐文件夹';
      notifyListeners();
      return;
    }
    _scanning = true;
    _cancelRequested = false;
    _error = null;
    _progress = const ScanProgress(processed: 0, total: 0, current: '');
    notifyListeners();

    final previous = <String, Track>{
      for (final track in _tracks)
        if (track.path != null) track.path!: track,
    };
    try {
      final result = await _scanner.scan(
        folders: _settings.libraryFolders,
        previous: previous,
        isCancelled: () => _cancelRequested,
        onProgress: (progress) {
          _progress = progress;
          if (progress.processed % 8 == 0 || progress.processed == progress.total) {
            notifyListeners();
          }
        },
      );
      if (result.cancelled) {
        _error = '扫描已取消';
      } else {
        _tracks = result.tracks;
        _rebuild();
        if (result.errors.isNotEmpty) {
          _error = result.errors.length == 1
              ? result.errors.first
              : '${result.errors.first}（另有 ${result.errors.length - 1} 个问题）';
        }
        await _store.save(_tracks);
        await _settings.markScanned();
        _lastScanAtMs = DateTime.now().millisecondsSinceEpoch;
      }
    } catch (error) {
      _error = '扫描失败：$error';
    } finally {
      _scanning = false;
      _progress = null;
      notifyListeners();
    }
  }

  void cancelScan() {
    if (!_scanning) return;
    _cancelRequested = true;
    notifyListeners();
  }

  Future<void> clearCache() async {
    await _store.clear();
    _tracks = const [];
    _starred.clear();
    await _prefs?.remove(_starredPrefsKey);
    _rebuild();
    notifyListeners();
  }

  List<Track> search(String query, {int limit = 100}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final results = <Track>[];
    for (final track in _tracks) {
      if (results.length >= limit) break;
      if (track.title.toLowerCase().contains(q) ||
          track.artist.toLowerCase().contains(q) ||
          track.album.toLowerCase().contains(q) ||
          track.genre.toLowerCase().contains(q)) {
        results.add(track);
      }
    }
    return results;
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void _persistStars() {
    final prefs = _prefs;
    if (prefs == null) return;
    final ids = _starred.toList(growable: false)..sort();
    unawaited(prefs.setStringList(_starredPrefsKey, ids));
  }

  void _rebuild() {
    _byId = <String, Track>{
      for (final track in _tracks) track.id: track,
    };

    final albumGroups = <String, List<Track>>{};
    for (final track in _tracks) {
      final key = track.albumId ?? albumIdFor(track.album, track.albumArtist);
      albumGroups.putIfAbsent(key, () => <Track>[]).add(track);
    }
    _albums = albumGroups.values.map(Album.fromTracks).toList(growable: false);
    _albums = [..._albums]
      ..sort((a, b) {
        final artist = a.displayArtist.toLowerCase().compareTo(
              b.displayArtist.toLowerCase(),
            );
        if (artist != 0) return artist;
        return a.displayTitle.toLowerCase().compareTo(
              b.displayTitle.toLowerCase(),
            );
      });

    final artistGroups = <String, List<Track>>{};
    for (final track in _tracks) {
      final name = track.displayArtist;
      artistGroups.putIfAbsent(name, () => <Track>[]).add(track);
    }
    _artists = artistGroups.entries.map((entry) {
      final relatedAlbums = _albums
          .where(
            (album) => album.tracks.any(
              (track) => track.displayArtist == entry.key,
            ),
          )
          .toList(growable: false);
      return Artist.fromTracks(entry.key, entry.value, relatedAlbums);
    }).toList(growable: false);
    _artists = [..._artists]
      ..sort(
        (a, b) => a.displayName.toLowerCase().compareTo(
              b.displayName.toLowerCase(),
            ),
      );
  }
}
