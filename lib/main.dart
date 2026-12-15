import 'package:flutter/material.dart';

import 'core/config/app_controller.dart';
import 'core/theme/app_theme.dart';
import 'shared/app_actions.dart';
import 'shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(WhiteLabelApp(controller: AppController()..start()));
}

class WhiteLabelApp extends StatefulWidget {
  const WhiteLabelApp({super.key, required this.controller});
  final AppController controller;

  @override
  State<WhiteLabelApp> createState() => _WhiteLabelAppState();
}

class _WhiteLabelAppState extends State<WhiteLabelApp>
    with WidgetsBindingObserver {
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.controller.refreshIfOld();
  }

  @override
  Widget build(BuildContext context) => AppScope(
        controller: widget.controller,
        child: Builder(builder: (context) {
          final config = AppScope.of(context).config;
          return MaterialApp(
            title: config?.appName ?? '',
            debugShowCheckedModeBanner: false,
            theme: config == null
                ? null
                : buildTheme(config.theme, Brightness.light),
            darkTheme: config == null
                ? null
                : buildTheme(config.theme, Brightness.dark),
            themeMode:
                config == null ? ThemeMode.system : themeModeOf(config.theme),
            builder: (context, child) {
              final scale = config?.theme.fontScale ?? 1;
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                    textScaler:
                        TextScaler.linear(media.textScaler.scale(1) * scale)),
                child: child!,
              );
            },
            home: const AppGate(onUpdate: openLink),
          );
        }),
      );
}
