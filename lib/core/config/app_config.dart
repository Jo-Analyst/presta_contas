import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Configurações técnicas do aplicativo carregadas fora do código-fonte via `.env`.
///
/// Apenas parâmetros de infraestrutura (nome do arquivo de banco e pasta de
/// backups). Os dados institucionais (órgão, unidade, município/UF e CNPJ)
/// são cadastrados na tela de Configurações e persistidos no SQLite na tabela
/// `instituicao_config`.
///
/// Quando o arquivo `.env` não existe (ex.: primeira execução ou ambiente de teste),
/// utiliza valores padrão seguros sem impedir o boot da aplicação.
class AppConfig {
  const AppConfig({
    required this.dbFileName,
    required this.backupDirName,
  });

  final String dbFileName;
  final String backupDirName;

  factory AppConfig.defaults() {
    return const AppConfig(
      dbFileName: 'presta_contas.db',
      backupDirName: 'backups_ps',
    );
  }

  /// Tenta carregar `.env` do diretório local (Windows) ou assets opcionais.
  /// Nunca propaga erro caso `.env` ainda não tenha sido criado.
  static Future<AppConfig> load() async {
    try {
      var loaded = false;
      if (!kIsWeb) {
        final localEnv = File('.env');
        if (await localEnv.exists()) {
          final content = await localEnv.readAsString();
          dotenv.loadFromString(envString: content, isOptional: true);
          loaded = true;
        }
      }
      if (!loaded) {
        await dotenv.load(fileName: '.env.example');
      }
    } catch (_) {
      // Mantém os padrões seguros abaixo.
    }

    String read(String key, String fallback) {
      if (!dotenv.isInitialized) return fallback;
      final value = dotenv.maybeGet(key)?.trim();
      return (value == null || value.isEmpty) ? fallback : value;
    }

    return AppConfig(
      dbFileName: read('DB_FILE_NAME', 'presta_contas.db'),
      backupDirName: read('BACKUP_DIR_NAME', 'backups_ps'),
    );
  }
}
