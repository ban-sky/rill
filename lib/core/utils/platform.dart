/// The native Windows runner owns the initial window size, title and minimum
/// constraints. Keeping this hook makes bootstrapping explicit on every
/// platform without pulling a desktop-only plugin into mobile builds.
Future<void> configureDesktopWindow() async {}
