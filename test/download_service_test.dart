import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rill/data/models/track.dart';
import 'package:rill/data/services/download_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late DownloadService downloads;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rill-download-test');
    downloads = DownloadService(
      directory: dir,
      client: MockClient((request) async {
        return http.Response.bytes(
          List<int>.generate(1024, (index) => index % 256),
          200,
          headers: {'content-type': 'audio/mpeg'},
        );
      }),
    );
    await downloads.load();
  });

  tearDown(() async {
    await downloads.flush();
    downloads.dispose();
    await dir.delete(recursive: true);
  });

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

  test('stores an explicit download and plays it locally', () async {
    expect(await downloads.download(track), isTrue);
    expect(downloads.entries, hasLength(1));
    expect(downloads.usageBytes, 1024);
    expect(downloads.entries.single.title, 'Test Song');
    final uri = downloads.localUri(track);
    expect(uri, isNotNull);
    expect(File.fromUri(Uri.parse(uri!)).existsSync(), isTrue);
    expect(await downloads.download(track), isTrue);
    expect(downloads.entries, hasLength(1));
  });

  test('removes the downloaded file', () async {
    await downloads.download(track);
    final path = downloads.entries.single.path;
    await downloads.remove(track.id);
    expect(downloads.entries, isEmpty);
    expect(downloads.usageBytes, 0);
    expect(File(path).existsSync(), isFalse);
  });
}
