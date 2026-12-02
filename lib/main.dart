import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/store.dart';
import 'ui/home.dart';
import 'ui/onboarding.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Archivo'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final s = Store();
  await s.load();
  runApp(FulcrumApp(s));
}

class FulcrumApp extends StatefulWidget {
  final Store store;
  const FulcrumApp(this.store, {super.key});
  @override
  State<FulcrumApp> createState() => _FulcrumAppState();
}

/// Drops focus when a screen opens, so the keyboard does not come back on return.
class _Unfocus extends NavigatorObserver {
  @override
  void didPush(Route route, Route? previousRoute) => FocusManager.instance.primaryFocus?.unfocus();
}

class _FulcrumAppState extends State<FulcrumApp> with WidgetsBindingObserver {
  final _unfocus = _Unfocus();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed) widget.store.flush();
  }

  @override
  Widget build(BuildContext context) => StoreScope(
        store: widget.store,
        child: Builder(builder: (context) {
          final s = StoreScope.of(context);
          return MaterialApp(
            title: 'Fulcrum',
            debugShowCheckedModeBanner: false,
            navigatorObservers: [_unfocus],
            theme: buildTheme(Palette.light, Brightness.light),
            darkTheme: buildTheme(Palette.dark, Brightness.dark),
            themeMode: switch (s.theme) { 'light' => ThemeMode.light, 'dark' => ThemeMode.dark, _ => ThemeMode.system },
            builder: (context, child) {
              final dark = Theme.of(context).brightness == Brightness.dark;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
                    statusBarColor: Colors.transparent, systemNavigationBarColor: context.c.surface),
                child: child!,
              );
            },
            home: s.profile == null ? const Onboarding() : const Home(),
          );
        }),
      );
}
