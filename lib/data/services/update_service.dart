import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

const bool kBetaBuild = true;

class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.tag,
    required this.notes,
    required this.assetName,
    required this.downloadUrl,
    required this.releaseUrl,
    required this.size,
  });

  final String version;
  final String tag;
  final String notes;
  final String assetName;
  final String downloadUrl;
  final String releaseUrl;
  final int size;
}

class UpdateService extends ChangeNotifier {
  UpdateService({http.Client? client}) : _http = client ?? http.Client();

  static const repo = 'ban-sky/rill';
  static const _latestUrl = 'https://api.github.com/repos/$repo/releases/latest';
  static const _channel = MethodChannel('rill/updater');

  final http.Client _http;

  String currentVersion = '1.0.0';
  UpdateInfo? available;
  String? error;
  bool checking = false;
  bool downloading = false;
  double progress = 0;

  bool get hasUpdate => available != null;

  Future<void> init({bool checkOnStart = true}) async {
    try {
      final info = await PackageInfo.fromPlatform();
      currentVersion = info.version;
      notifyListeners();
    } catch (_) {
      // Keep the compile-time fallback; package info is unavailable on some test hosts.
    }
    if (checkOnStart) unawaited(check(silent: true));
  }

  Future<void> check({bool silent = false}) async {
    if (checking || downloading) return;
    checking = true;
    error = null;
    notifyListeners();
    try {
      final response = await _http.get(
        Uri.parse(_latestUrl),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'Rill-Updater',
        },
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw Exception('GitHub 返回 HTTP ${response.statusCode}');
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map) throw Exception('更新信息格式不正确');
      final tag = (data['tag_name'] ?? '').toString();
      final version = tag.replaceFirst(RegExp(r'^[vV]'), '');
      if (version.isEmpty) throw Exception('没有找到版本号');
      if (compareVersions(version, currentVersion) <= 0) {
        available = null;
        return;
      }

      final assets = (data['assets'] is List) ? data['assets'] as List : const [];
      Map? selected;
      for (final raw in assets) {
        if (raw is! Map) continue;
        final name = (raw['name'] ?? '').toString().toLowerCase();
        if (Platform.isWindows && name.endsWith('.exe') && name.contains('setup')) {
          selected = raw;
          break;
        }
        if (Platform.isAndroid && name.endsWith('.apk')) {
          selected = raw;
          break;
        }
      }
      if (selected == null) {
        throw Exception('新版本没有适用于当前平台的安装包');
      }
      available = UpdateInfo(
        version: version,
        tag: tag,
        notes: (data['body'] ?? '').toString().trim(),
        assetName: (selected['name'] ?? '').toString(),
        downloadUrl: (selected['browser_download_url'] ?? '').toString(),
        releaseUrl: (data['html_url'] ?? 'https://github.com/$repo/releases').toString(),
        size: int.tryParse((selected['size'] ?? '').toString()) ?? 0,
      );
    } catch (err) {
      if (!silent) error = _friendly(err);
      if (silent) error = null;
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  Future<void> downloadAndInstall() async {
    final info = available;
    if (info == null || downloading) return;
    downloading = true;
    progress = 0;
    error = null;
    notifyListeners();
    try {
      final dir = Directory('${(await getTemporaryDirectory()).path}/updates');
      await dir.create(recursive: true);
      final safeName = info.assetName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final file = File('${dir.path}/$safeName');
      final request = http.Request('GET', Uri.parse(info.downloadUrl));
      request.headers['User-Agent'] = 'Rill-Updater';
      final response = await _http.send(request).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw Exception('下载失败：HTTP ${response.statusCode}');
      }
      final total = response.contentLength ?? info.size;
      var received = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in response.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            final next = (received / total).clamp(0.0, 1.0);
            if (next - progress >= 0.01) {
              progress = next;
              notifyListeners();
            }
          }
        }
      } finally {
        await sink.close();
      }
      progress = 1;
      notifyListeners();

      if (Platform.isAndroid) {
        final installed = await _channel.invokeMethod<bool>(
          'installApk',
          {'path': file.path},
        );
        if (installed != true) throw Exception('无法启动 APK 安装器');
      } else if (Platform.isWindows) {
        await Process.start(file.path, const [], mode: ProcessStartMode.detached);
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        exit(0);
      } else {
        throw Exception('当前平台暂不支持自动安装');
      }
    } catch (err) {
      error = _friendly(err);
    } finally {
      downloading = false;
      notifyListeners();
    }
  }

  String _friendly(Object err) {
    if (err is TimeoutException) return '连接 GitHub 超时，请稍后重试';
    if (err is SocketException) return '网络不可用，请检查网络连接';
    final text = err.toString();
    return text.startsWith('Exception: ') ? text.substring(11) : text;
  }
}

int compareVersions(String a, String b) {
  List<int> parts(String value) {
    final clean = value.split('+').first.split('-').first.trim();
    return clean
        .split('.')
        .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
  }

  final left = parts(a);
  final right = parts(b);
  final length = left.length > right.length ? left.length : right.length;
  for (var index = 0; index < length; index++) {
    final l = index < left.length ? left[index] : 0;
    final r = index < right.length ? right[index] : 0;
    if (l != r) return l.compareTo(r);
  }
  return 0;
}
