import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/data/services/stream_cache_service.dart';
import 'package:rill/state/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late StreamCacheService cache;
  late SettingsController settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'stream_cache_enabled': true,
      'stream_cache_limit_mb': 512,
    });
    settings = await SettingsController.load();
    dir = await Directory.systemTemp.createTemp('rill-cache-test');
    cache = StreamCacheService(
      settings: settings,
      directory: dir,
      client: MockClient((request) async {
        return http.Response.bytes(
          List<int>.generate(1024, (index) => index % 256),
          200,
          headers: {'content-type': 'audio/mpeg'},
        );
      }),
    );
    await cache.load();
  });

  tearDown(() async {
    await cache.flush();
    cache.dispose();
    await dir.delete(recursive: true);
  });

  test('downloads a stream and reuses the cached file', () async {
    const track = Track(
      id: 'remote-1',
      title: 'Test Song',
      artist: 'Artist',
      album: 'Album',
      albumArtist: 'Artist',
      duration: Duration(seconds: 12),
      streamUrl: 'http://server/rest/stream?id=1',
      source: TrackSource.online,
    );

    final first = await cache.playbackUri(track);
    expect(first, track.streamUrl);

    for (var i = 0; i < 50 && cache.entries.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    expect(cache.entries, hasLength(1));
    expect(cache.usageBytes, 1024);
    expect(cache.entries.single.title, 'Test Song');
    final cachedUri = await cache.playbackUri(track);
    expect(cachedUri, startsWith('file://'));
    expect(File.fromUri(Uri.parse(cachedUri)).existsSync(), isTrue);
  });

  test('removes cached files', () async {
    const track = Track(
      id: 'remote-2',
      title: 'Another Song',
      artist: 'Artist',
      album: 'Album',
      albumArtist: 'Artist',
      duration: Duration(seconds: 9),
      streamUrl: 'http://server/rest/stream?id=2',
      source: TrackSource.online,
    );
    await cache.playbackUri(track);
    for (var i = 0; i < 50 && cache.entries.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(cache.entries, hasLength(1));
    await cache.remove(track.id);
    expect(cache.entries, isEmpty);
    expect(cache.usageBytes, 0);
  });
}
