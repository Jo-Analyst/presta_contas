import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:window_manager/window_manager.dart';
import 'dart:io';

import 'app.dart';
import 'controllers/instituicao_controller.dart';
import 'controllers/theme_controller.dart';
import 'core/di/service_locator.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  

  if (Platform.isWindows) {
    await windowManager.ensureInitialized();

    const windowOptions = WindowOptions(
      minimumSize: Size(960, 640),
      center: true,
    );

    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.maximize();
      await windowManager.show();
      await windowManager.focus();
    });
  }

  await initializeDateFormatting('pt_BR');
  await setupServiceLocator();
  await getIt<ThemeController>().carregar();
  await getIt<InstituicaoController>().carregar();
  runApp(const PrestaContasApp());
}
