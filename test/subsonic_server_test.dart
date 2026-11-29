import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:rill/data/models/track.dart';
import 'package:rill/server/subsonic_server.dart';

void main() {
  late Directory temp;
  late SubsonicServer server;
  late String base;
  late Track track;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('rill-subsonic-');
    final file = File('${temp.path}${Platform.pathSeparator}track.mp3');
    final bytes = List<int>.generate(2048, (index) => index % 251);
    await file.writeAsBytes(bytes);
    track = Track(
      id: 'so-test',
      title: 'Test Song',
      artist: 'Test Artist',
      album: 'Test Album',
      albumArtist: 'Test Artist',
      duration: const Duration(seconds: 3),
      path: file.path,
      size: bytes.length,
      addedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    server = SubsonicServer(
      data: SubsonicDataSource(
        songs: () => [track],
        albums: () => const [],
        artists: () => const [],
        trackById: (id) => id == track.id ? track : null,
        albumById: (_) => null,
        artistById: (_) => null,
        lyricsFor: (_) async => null,
        isStarred: (_) => false,
        setStarred: (_, __) {},
        isScanning: () => false,
        requestScan: () async {},
      ),
      username: 'rill',
      password: 'secret-pass',
      port: 0,
    );
    await server.start();
    final uri = Uri.parse(server.baseUrl!);
    base = 'http://127.0.0.1:${uri.port}';
  });

  tearDown(() async {
    await server.stop();
    await temp.delete(recursive: true);
  });

  test('rejects wrong credentials with Subsonic error 40', () async {
    final response = await http.get(
      Uri.parse('$base/rest/ping.view?u=rill&p=wrong&v=1.16.1&c=test'),
    );
    expect(response.statusCode, 200);
    expect(response.body, contains('code="40"'));
  });

  test('ping succeeds and reports an XML envelope', () async {
    final response = await http.get(
      Uri.parse('$base/rest/ping.view?u=rill&p=secret-pass&v=1.16.1&c=test'),
    );
    expect(response.statusCode, 200);
    expect(response.headers['content-type'], contains('application/xml'));
    expect(response.body, contains('status="ok"'));
  });

  test('stream supports byte ranges', () async {
    final response = await http.get(
      Uri.parse(
        '$base/rest/stream.view?u=rill&p=secret-pass&v=1.16.1&c=test&id=so-test',
      ),
      headers: {'range': 'bytes=10-19'},
    );
    expect(response.statusCode, 206);
    expect(response.bodyBytes, hasLength(10));
    expect(response.headers['content-range'], 'bytes 10-19/2048');
    expect(response.bodyBytes.first, 10);
  });
}
