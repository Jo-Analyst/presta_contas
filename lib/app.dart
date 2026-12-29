import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:signals_flutter/signals_flutter.dart';

import 'controllers/theme_controller.dart';
import 'core/di/service_locator.dart';
import 'core/theme/app_theme.dart';
import 'pages/home_shell_page.dart';

class PrestaContasApp extends StatelessWidget {
  const PrestaContasApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeCtrl = getIt<ThemeController>();

    return SignalBuilder(
      builder: (context) => MaterialApp(
        title: 'Prestação de Contas',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeCtrl.mode.value,
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const HomeShellPage(),
      ),
    );
  }
}
