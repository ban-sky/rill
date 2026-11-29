import 'dart:math';

/// A saved Navidrome / Subsonic-compatible server.
class RemoteServer {
  const RemoteServer({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.username,
    required this.password,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String username;
  final String password;

  String get label => name.trim().isEmpty ? Uri.parse(baseUrl).host : name;

  factory RemoteServer.create({
    required String name,
    required String baseUrl,
    required String username,
    required String password,
  }) {
    final random = Random.secure();
    final suffix = List.generate(4, (_) => random.nextInt(65536).toRadixString(16)).join();
    return RemoteServer(
      id: 'srv-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-$suffix',
      name: name.trim(),
      baseUrl: normalizeBaseUrl(baseUrl),
      username: username.trim(),
      password: password,
    );
  }

  factory RemoteServer.fromJson(Map<String, dynamic> json) {
    return RemoteServer(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      baseUrl: normalizeBaseUrl((json['baseUrl'] ?? '').toString()),
      username: (json['username'] ?? '').toString(),
      password: (json['password'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'baseUrl': baseUrl,
        'username': username,
        'password': password,
      };

  RemoteServer copyWith({
    String? name,
    String? baseUrl,
    String? username,
    String? password,
  }) {
    return RemoteServer(
      id: id,
      name: name ?? this.name,
      baseUrl: baseUrl == null ? this.baseUrl : normalizeBaseUrl(baseUrl),
      username: username ?? this.username,
      password: password ?? this.password,
    );
  }

  /// Normalizes a server address and strips an accidentally pasted `/rest` suffix.
  static String normalizeBaseUrl(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return value;
    if (!value.contains('://')) value = 'http://$value';
    var uri = Uri.tryParse(value);
    if (uri == null || uri.host.isEmpty) return value.replaceAll(RegExp(r'/+$'), '');
    var path = uri.path;
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    if (path.endsWith('/rest')) path = path.substring(0, path.length - 5);
    if (path.endsWith('/rest')) path = path.substring(0, path.length - 5);
    final rebuilt = Uri(
      scheme: uri.scheme,
      userInfo: uri.userInfo,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: path,
    );
    return rebuilt.toString().replaceAll(RegExp(r'/+$'), '');
  }
}
