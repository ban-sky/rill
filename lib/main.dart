import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/app_theme.dart';
import 'package:rill/core/utils/platform.dart';
import 'package:rill/data/repositories/library_store.dart';
import 'package:rill/data/scanner/library_scanner.dart';
import 'package:rill/data/services/lyrics_service.dart';
import 'package:rill/data/services/online_music_service.dart';
import 'package:rill/data/services/update_service.dart';
import 'package:rill/features/shell/app_shell.dart';
import 'package:rill/server/server_service.dart';
import 'package:rill/state/library_controller.dart';
import 'package:rill/state/player_controller.dart';
import 'package:rill/state/remote_library_controller.dart';
import 'package:rill/state/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  try {
    await configureDesktopWindow();
    if (isMobile) {
      await ensureAndroidAudioPermission();
    }

    final settings = await SettingsController.load();
    final supportDirectory = await getApplicationSupportDirectory();
    await supportDirectory.create(recursive: true);
    final coversDirectory = Directory(
      '${supportDirectory.path}${Platform.pathSeparator}covers',
    );
    final lyrics = LyricsService(settings: settings);
    final library = LibraryController(
      settings: settings,
      store: LibraryStore(supportDirectory),
      scanner: LibraryScanner(coversDirectory: coversDirectory),
    );
    await library.load();
    final player = PlayerController(settings: settings, lyricsService: lyrics);
    final server = ServerService(
      settings: settings,
      library: library,
      lyrics: lyrics,
    );
    final online = OnlineMusicService(settings: settings);
    final prefs = await SharedPreferences.getInstance();
    final remote = RemoteLibraryController(prefs);
    await remote.load();
    final updates = UpdateService();

    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsController>.value(value: settings),
          Provider<LyricsService>.value(value: lyrics),
          ChangeNotifierProvider<LibraryController>.value(value: library),
          ChangeNotifierProvider<PlayerController>.value(value: player),
          ChangeNotifierProvider<ServerService>.value(value: server),
          Provider<OnlineMusicService>.value(value: online),
          ChangeNotifierProvider<RemoteLibraryController>.value(value: remote),
          ChangeNotifierProvider<UpdateService>.value(value: updates),
        ],
        child: const RillApp(),
      ),
    );

    unawaited(server.autoStart());
    unawaited(updates.init());
    if (settings.scanOnLaunch && settings.libraryFolders.isNotEmpty) {
      unawaited(library.scan());
    }
  } catch (error, stack) {
    runApp(_BootstrapErrorApp(error: error, stack: stack));
  }
}

class RillApp extends StatelessWidget {
  const RillApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    return MaterialApp(
      title: '溪音 Rill',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [
        Locale('zh', 'CN'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const AppShell(),
    );
  }
}

class _BootstrapErrorApp extends StatelessWidget {
  const _BootstrapErrorApp({required this.error, required this.stack});

  final Object error;
  final StackTrace stack;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline_rounded, size: 32),
                  const SizedBox(height: 16),
                  const Text(
                    '溪音启动失败',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  SelectableText(
                    '$error',
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  ExpansionTile(
                    title: const Text('技术细节'),
                    tilePadding: EdgeInsets.zero,
                    children: [
                      SelectableText(
                        '$stack',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
