import 'dart:io';

import 'package:permission_handler/permission_handler.dart';
import 'package:rill/core/utils/format.dart';
import 'package:url_launcher/url_launcher.dart';

bool get isDesktop =>
    Platform.isWindows || Platform.isLinux || Platform.isMacOS;

bool get isMobile => Platform.isAndroid || Platform.isIOS;

/// The native Windows runner owns the initial window size, title and minimum
/// constraints. Keeping this hook makes bootstrapping explicit on every
/// platform without pulling a desktop-only plugin into mobile builds.
Future<void> configureDesktopWindow() async {}

String? defaultMusicDirectory() {
  final env = Platform.environment;
  if (Platform.isWindows) {
    final home = env['USERPROFILE'];
    if (home == null || home.isEmpty) return null;
    return '$home\\Music';
  }
  if (Platform.isAndroid) return '/storage/emulated/0/Music';
  final home = env['HOME'];
  if (home == null || home.isEmpty) return null;
  return '$home/Music';
}

Future<bool> ensureAndroidAudioPermission() async {
  if (!Platform.isAndroid) return true;

  final manage = await Permission.manageExternalStorage.status;
  if (manage.isGranted) return true;
  final manageResult = await Permission.manageExternalStorage.request();
  if (manageResult.isGranted) return true;

  final audio = await Permission.audio.status;
  if (audio.isGranted) return true;
  final audioResult = await Permission.audio.request();
  return audioResult.isGranted;
}

Future<bool> openExternal(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

String describePath(String path) => formatFilePath(path);
