import 'package:flutter_test/flutter_test.dart';
import 'package:rill/data/remote/remote_server.dart';
import 'package:rill/data/services/update_service.dart';

void main() {
  group('version comparison', () {
    test('orders semantic versions numerically', () {
      expect(compareVersions('1.1.0', '1.0.0'), greaterThan(0));
      expect(compareVersions('v1.1.0', '1.1.0'), 0);
      expect(compareVersions('1.1.0+2', '1.1.0'), 0);
      expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
      expect(compareVersions('1.0', '1.0.1'), lessThan(0));
    });
  });

  group('remote server URLs', () {
    test('adds a scheme and removes trailing slashes', () {
      expect(
        RemoteServer.normalizeBaseUrl('music.example.com/'),
        'http://music.example.com',
      );
      expect(
        RemoteServer.normalizeBaseUrl(' https://music.example.com/rest/ '),
        'https://music.example.com',
      );
      expect(
        RemoteServer.normalizeBaseUrl('https://music.example.com/navidrome/rest'),
        'https://music.example.com/navidrome',
      );
    });

    test('round trips saved credentials without exposing them in the label', () {
      final server = RemoteServer.create(
        name: '家里的 Navidrome',
        baseUrl: 'https://music.example.com/rest/',
        username: 'rill',
        password: 'secret',
      );
      final restored = RemoteServer.fromJson(server.toJson());
      expect(restored.baseUrl, 'https://music.example.com');
      expect(restored.username, 'rill');
      expect(restored.password, 'secret');
      expect(restored.label, '家里的 Navidrome');
    });
  });
}
