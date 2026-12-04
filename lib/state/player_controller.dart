import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart' hide Track;
import 'package:rill/data/models/lyrics.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/data/services/lyrics_service.dart';
import 'package:rill/data/services/download_service.dart';
import 'package:rill/state/settings_controller.dart';

enum RepeatMode { off, all, one }

class PlayerController extends ChangeNotifier {
  PlayerController({
    required SettingsController settings,
    required LyricsService lyricsService,
    required DownloadService downloads,
    Future<void> Function(Track track)? onTrackStarted,
  })  : _settings = settings,
        _lyricsService = lyricsService,
        _downloads = downloads,
        _onTrackStarted = onTrackStarted {
    _player = Player();
    _subscriptions.addAll(<StreamSubscription<dynamic>>[
      _player.stream.playing.listen((value) {
        _playing = value;
        _notify();
      }),
      _player.stream.position.listen((value) {
        _position = value;
        _notify();
      }),
      _player.stream.duration.listen((value) {
        if (value > Duration.zero) _duration = value;
        _notify();
      }),
      _player.stream.buffering.listen((value) {
        _buffering = value;
        _notify();
      }),
      _player.stream.completed.listen((value) {
        if (value) unawaited(_onCompleted());
      }),
      _player.stream.error.listen((value) {
        _error = value;
        _notify();
      }),
    ]);
    _volume = _settings.volume;
    unawaited(_player.setVolume(_volume * 100));
  }

  final SettingsController _settings;
  final LyricsService _lyricsService;
  final DownloadService _downloads;
  final Future<void> Function(Track track)? _onTrackStarted;
  late final Player _player;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final List<Track> _queue = [];
  int _index = -1;
  Track? _current;
  bool _playing = false;
  bool _buffering = false;
  bool _disposed = false;
  bool _shuffle = false;
  RepeatMode _repeat = RepeatMode.off;
  double _volume = 0.8;
  double _lastNonZeroVolume = 0.8;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Lyrics? _lyrics;
  bool _lyricsLoading = false;
  String? _error;
  double _speed = 1.0;
  Timer? _sleepTimer;
  DateTime? _sleepAt;

  Track? get current => _current;
  List<Track> get queue => List.unmodifiable(_queue);
  int get currentIndex => _index;
  bool get playing => _playing;
  bool get buffering => _buffering;
  bool get shuffle => _shuffle;
  RepeatMode get repeat => _repeat;
  double get volume => _volume;
  double get speed => _speed;
  Duration? get sleepRemaining {
    final at = _sleepAt;
    if (at == null) return null;
    final left = at.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  Duration get position => _position;
  Duration get duration => _duration > Duration.zero
      ? _duration
      : (_current?.duration ?? Duration.zero);
  Lyrics? get lyrics => _lyrics;
  bool get lyricsLoading => _lyricsLoading;
  String? get error => _error;

  bool get hasCurrent => _current != null;
  bool get hasNext =>
      _index >= 0 && (_shuffle || _index + 1 < _queue.length);
  bool get hasPrevious => _index > 0;

  double get progress {
    final total = duration.inMilliseconds;
    if (total <= 0) return 0;
    return (_position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  Future<void> playTrack(
    Track track, {
    List<Track>? queue,
    int? index,
    bool autoPlay = true,
  }) async {
    if (queue != null) {
      _queue
        ..clear()
        ..addAll(queue);
      _index = index ?? _queue.indexWhere((item) => item.id == track.id);
      if (_index < 0 || _index >= _queue.length) _index = 0;
    } else if (_queue.isEmpty) {
      _queue.add(track);
      _index = 0;
    } else {
      final existing = _queue.indexWhere((item) => item.id == track.id);
      if (existing >= 0) {
        _index = existing;
      } else {
        _queue.add(track);
        _index = _queue.length - 1;
      }
    }
    await _playAt(_index, autoPlay: autoPlay);
  }

  Future<void> playQueue(
    List<Track> tracks, {
    int index = 0,
    bool autoPlay = true,
  }) async {
    if (tracks.isEmpty) return;
    _queue
      ..clear()
      ..addAll(tracks);
    _index = index.clamp(0, _queue.length - 1);
    await _playAt(_index, autoPlay: autoPlay);
  }

  Future<void> _playAt(int index, {bool autoPlay = true}) async {
    if (index < 0 || index >= _queue.length) return;
    _index = index;
    final track = _queue[index];
    _current = track;
    _error = null;
    _position = Duration.zero;
    _duration = track.duration;
    _lyrics = null;
    _lyricsLoading = true;
    _notify();

    final uri = _downloads.localUri(track) ?? track.playUri ?? '';
    if (uri.isEmpty) {
      _error = '这首歌没有可播放的地址';
      _lyricsLoading = false;
      _notify();
      return;
    }

    try {
      await _player.open(Media(uri), play: autoPlay);
      await _player.setVolume(_volume * 100);
      await _player.setRate(_speed);
      unawaited(_onTrackStarted?.call(track));
    } catch (error) {
      _error = '无法播放：$error';
      _notify();
    }

    final requestedId = track.id;
    unawaited(_loadLyrics(track, requestedId));
  }

  Future<void> _loadLyrics(Track track, String requestedId) async {
    final result = await _lyricsService.getLyrics(track);
    if (_disposed || _current?.id != requestedId) return;
    _lyrics = result;
    _lyricsLoading = false;
    _notify();
  }

  Future<void> togglePlay() async {
    if (_current == null) return;
    if (_playing) {
      await _player.pause();
    } else {
      if (_position >= duration && duration > Duration.zero) {
        await _player.seek(Duration.zero);
      }
      await _player.play();
    }
  }

  Future<void> pause() => _player.pause();

  Future<void> resume() => _player.play();

  Future<void> seek(Duration position) async {
    final total = duration;
    var target = position;
    if (target.isNegative) target = Duration.zero;
    if (total > Duration.zero && target > total) target = total;
    await _player.seek(target);
    _position = target;
    _notify();
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    if (_volume > 0) _lastNonZeroVolume = _volume;
    await _player.setVolume(_volume * 100);
    await _settings.setVolume(_volume);
    _notify();
  }

  Future<void> toggleMute() async {
    if (_volume > 0) {
      _lastNonZeroVolume = _volume;
      await setVolume(0);
    } else {
      await setVolume(_lastNonZeroVolume);
    }
  }

  Future<void> setSpeed(double value) async {
    _speed = value.clamp(0.5, 2.0);
    await _player.setRate(_speed);
    _notify();
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (duration == null || duration <= Duration.zero) {
      _sleepAt = null;
      _notify();
      return;
    }
    _sleepAt = DateTime.now().add(duration);
    _sleepTimer = Timer(duration, () async {
      await pause();
      _sleepAt = null;
      _sleepTimer = null;
      _notify();
    });
    _notify();
  }

  Future<void> reloadLyrics() async {
    final track = _current;
    if (track == null) return;
    _lyricsService.forget(track);
    _lyrics = null;
    _lyricsLoading = true;
    _notify();
    await _loadLyrics(track, track.id);
  }

  Future<void> next({bool autoPlay = true}) async {
    if (_queue.isEmpty) return;
    if (_shuffle) {
      if (_queue.length == 1) {
        await seek(Duration.zero);
        await resume();
        return;
      }
      var nextIndex = _index;
      final random = Random();
      while (nextIndex == _index) {
        nextIndex = random.nextInt(_queue.length);
      }
      await _playAt(nextIndex, autoPlay: autoPlay);
      return;
    }
    var nextIndex = _index + 1;
    if (nextIndex >= _queue.length) {
      if (_repeat == RepeatMode.all) {
        nextIndex = 0;
      } else {
        return;
      }
    }
    await _playAt(nextIndex, autoPlay: autoPlay);
  }

  Future<void> previous() async {
    if (_queue.isEmpty) return;
    if (_position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }
    var prevIndex = _index - 1;
    if (prevIndex < 0) {
      if (_repeat == RepeatMode.all) {
        prevIndex = _queue.length - 1;
      } else {
        await seek(Duration.zero);
        return;
      }
    }
    await _playAt(prevIndex);
  }

  Future<void> _onCompleted() async {
    if (_disposed) return;
    if (_repeat == RepeatMode.one) {
      await seek(Duration.zero);
      await resume();
      return;
    }
    if (_shuffle || _index + 1 < _queue.length || _repeat == RepeatMode.all) {
      await next();
    } else {
      _playing = false;
      _position = duration;
      _notify();
    }
  }

  void toggleShuffle() {
    _shuffle = !_shuffle;
    _notify();
  }

  void cycleRepeat() {
    _repeat = switch (_repeat) {
      RepeatMode.off => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.off,
    };
    _notify();
  }

  void addToQueue(Track track, {bool playNext = false}) {
    if (playNext && _index >= 0) {
      _queue.insert(_index + 1, track);
    } else {
      _queue.add(track);
    }
    if (_current == null) {
      _index = 0;
      unawaited(_playAt(0));
    }
    _notify();
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= _queue.length) return;
    final removingCurrent = index == _index;
    _queue.removeAt(index);
    if (removingCurrent) {
      if (_queue.isEmpty) {
        _current = null;
        _index = -1;
        unawaited(_player.stop());
      } else {
        _index = index.clamp(0, _queue.length - 1);
        unawaited(_playAt(_index));
      }
    } else if (index < _index) {
      _index--;
    }
    _notify();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    if (newIndex > oldIndex) newIndex--;
    if (newIndex < 0 || newIndex >= _queue.length) return;
    final item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);
    if (_index == oldIndex) {
      _index = newIndex;
    } else if (oldIndex < _index && newIndex >= _index) {
      _index--;
    } else if (oldIndex > _index && newIndex <= _index) {
      _index++;
    }
    _notify();
  }

  void clearQueue() {
    _queue.clear();
    _index = -1;
    _current = null;
    _lyrics = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    unawaited(_player.stop());
    _notify();
  }

  void clearError() {
    _error = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    unawaited(_player.dispose());
    super.dispose();
  }
}
