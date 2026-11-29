import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rill/data/remote/remote_server.dart';
import 'package:rill/data/remote/subsonic_client.dart';

void main() {
  const server = RemoteServer(
    id: 'srv-1',
    name: '家里',
    baseUrl: 'http://music.local:4533',
    username: 'demo',
    password: 'secret',
  );

  test('lists albums using token auth and JSON', () async {
    final api = SubsonicClient(
      server,
      httpClient: MockClient((request) async {
        expect(request.url.path, '/rest/getAlbumList2.view');
        expect(request.url.queryParameters['u'], 'demo');
        expect(request.url.queryParameters['f'], 'json');
        expect(request.url.queryParameters['t'], isNotEmpty);
        expect(request.url.queryParameters['s'], isNotEmpty);
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'version': '1.16.1',
              'albumList2': {
                'album': [
                  {
                    'id': 'al-1',
                    'name': 'Quiet Hours',
                    'artist': 'Rill',
                    'songCount': 8,
                    'duration': 1800,
                    'coverArt': 'al-1',
                  },
                ],
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final albums = await api.getAlbumList2();
    expect(albums, hasLength(1));
    expect(albums.single.name, 'Quiet Hours');
    expect(albums.single.songCount, 8);
    expect(albums.single.coverUrl, contains('/rest/getCoverArt.view'));
  });

  test('maps album songs into playable remote tracks', () async {
    final api = SubsonicClient(
      server,
      httpClient: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'album': {
                'id': 'al-1',
                'name': 'Quiet Hours',
                'artist': 'Rill',
                'coverArt': 'al-1',
                'year': 2026,
                'song': [
                  {
                    'id': 'so-1',
                    'title': 'Paper Moon',
                    'artist': 'Rill',
                    'duration': 245,
                    'track': 2,
                    'album': 'Quiet Hours',
                  },
                ],
              },
            },
          }),
          200,
        );
      }),
    );

    final detail = await api.getAlbum('al-1');
    expect(detail.album.name, 'Quiet Hours');
    expect(detail.songs, hasLength(1));
    final track = detail.songs.single;
    expect(track.title, 'Paper Moon');
    expect(track.playUri, contains('/rest/stream.view'));
    expect(track.albumId, 'srv-album-srv-1-al-1');
    expect(track.provider, '家里');
  });

  test('surfaces Subsonic error messages', () async {
    final api = SubsonicClient(
      server,
      httpClient: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'failed',
              'error': {'code': 40, 'message': 'Wrong username or password'},
            },
          }),
          200,
        );
      }),
    );

    expect(
      () => api.ping(),
      throwsA(
        isA<SubsonicException>()
            .having((error) => error.code, 'code', 40)
            .having((error) => error.message, 'message', 'Wrong username or password'),
      ),
    );
  });
}
