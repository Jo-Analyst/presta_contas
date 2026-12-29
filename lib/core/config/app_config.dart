import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Configurações institucionais carregadas fora do código-fonte via `.env`.
///
/// Quando o arquivo `.env` não existe (ex.: primeira execução ou ambiente de teste),
/// utiliza valores padrão seguros sem impedir o boot da aplicação.
class AppConfig {
  const AppConfig({
    required this.orgaoNome,
    required this.unidadeNome,
    required this.municipioUf,
    required this.cnpjOrgao,
    required this.coordenadorPadrao,
    required this.coordenadorCargo,
    required this.coordenadorMatricula,
    required this.dbFileName,
    required this.backupDirName,
    required this.envLoaded,
  });

  final String orgaoNome;
  final String unidadeNome;
  final String municipioUf;
  final String cnpjOrgao;
  final String coordenadorPadrao;
  final String coordenadorCargo;
  final String coordenadorMatricula;
  final String dbFileName;
  final String backupDirName;
  final bool envLoaded;

  factory AppConfig.defaults() {
    return const AppConfig(
      orgaoNome: 'Prefeitura Municipal Felício dos Santos',
      unidadeNome: 'Secretaria Municipal de Promoção Social',
      municipioUf: 'Felício dos Santos-MG',
      cnpjOrgao: '17.754.201/0001-87',
      coordenadorPadrao: '',
      coordenadorCargo: '',
      coordenadorMatricula: '',
      dbFileName: 'presta_contas.db',
      backupDirName: 'backups_ps',
      envLoaded: false,
    );
  }

  /// Tenta carregar `.env` do diretório local (Windows) ou assets opcionais.
  /// Nunca propaga erro caso `.env` ainda não tenha sido criado.
  static Future<AppConfig> load() async {
    var loaded = false;
    try {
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
      loaded = false;
    }

    String read(String key, String fallback) {
      if (!dotenv.isInitialized) return fallback;
      final value = dotenv.maybeGet(key)?.trim();
      return (value == null || value.isEmpty) ? fallback : value;
    }

    return AppConfig(
      orgaoNome: read('ORGAO_NOME', 'Prefeitura Municipal Felício dos Santos'),
      unidadeNome: read(
        'UNIDADE_NOME',
        'Secretaria Municipal de Promoção Social',
      ),
      municipioUf: read('MUNICIPIO_UF', 'Felício dos Santos-MG'),
      cnpjOrgao: read('CNPJ_ORGAO', '17.754.201/0001-87'),
      coordenadorPadrao: read('COORDENADOR_PADRAO', ''),
      coordenadorCargo: read('COORDENADOR_CARGO', ''),
      coordenadorMatricula: read('COORDENADOR_MATRICULA', ''),
      dbFileName: read('DB_FILE_NAME', 'presta_contas.db'),
      backupDirName: read('BACKUP_DIR_NAME', 'backups_ps'),
      envLoaded: loaded,
    );
  }
}
