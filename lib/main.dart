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
      try {
        // Maximiza ANTES de exibir para a janela já nascer maximizada,
        // evitando a transição visível de "abre pequeno e maximiza".
        await windowManager.maximize();
        await windowManager.show();
        await windowManager.focus();
      } catch (e) {
        debugPrint('[window] erro ao mostrar/maximizar: $e');
      }
    });
  }

  await initializeDateFormatting('pt_BR');
  await setupServiceLocator();
  await getIt<ThemeController>().carregar();
  await getIt<InstituicaoController>().carregar();
  runApp(const PrestaContasApp());

  if (Platform.isWindows) {
    // Fallback: garante maximização após o primeiro frame, pois o Windows
    // pode ignorar maximize() chamado antes da janela estar visível.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(milliseconds: 300));
      try {
        // Só maximiza se ainda não estiver — evita a transição visível
        // de re-maximizar (efeito de "fecha e abre").
        if (!await windowManager.isMaximized()) {
          await windowManager.maximize();
        }
        await windowManager.focus();
      } catch (e) {
        debugPrint('[window] erro no fallback de maximização: $e');
      }
    });
  }
}
