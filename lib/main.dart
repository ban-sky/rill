import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'core/utils/platform.dart';
import 'data/services/artwork_service.dart';
import 'data/services/download_service.dart';
import 'data/services/lyrics_service.dart';
import 'data/services/play_history_service.dart';
import 'data/services/update_service.dart';
import 'features/shell/app_shell.dart';
import 'state/player_controller.dart';
import 'state/remote_library_controller.dart';
import 'state/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await configureDesktopWindow();
  try {
    final settings = await SettingsController.load();
    final lyrics = LyricsService(settings: settings);
    final prefs = await SharedPreferences.getInstance();
    final remote = RemoteLibraryController(prefs);
    await remote.load();
    final downloads = await DownloadService.create();
    final artwork = ArtworkService();
    final history = PlayHistoryService(prefs);
    final player = PlayerController(
      settings: settings,
      lyricsService: lyrics,
      downloads: downloads,
      onTrackStarted: (track) async {
        unawaited(remote.scrobble(track));
        await history.record(track);
      },
    );
    final updates = UpdateService();

    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          Provider.value(value: lyrics),
          ChangeNotifierProvider.value(value: downloads),
          Provider.value(value: artwork),
          ChangeNotifierProvider.value(value: history),
          ChangeNotifierProvider.value(value: remote),
          ChangeNotifierProvider.value(value: player),
          ChangeNotifierProvider.value(value: updates),
        ],
        child: const RillApp(),
      ),
    );
    unawaited(updates.init());
  } catch (error, stack) {
    runApp(_BootstrapErrorApp(error: error, stack: stack));
  }
}

class RillApp extends StatelessWidget {
  const RillApp({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<SettingsController>().themeMode;
    return MaterialApp(
      title: '溪音 Rill Beta',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: mode,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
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
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('溪音 Rill 启动失败', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Text('$error'),
                  const SizedBox(height: 16),
                  Text('$stack', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
