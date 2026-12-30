import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../config/app_config.dart';
import '../errors/app_exception.dart';
import '../utils/platform_utils.dart';
import 'database_migrations.dart';

/// Gerenciador singleton do SQLite com suporte Android (`sqflite` nativo)
/// e Windows desktop (`sqflite_common_ffi`).
class DatabaseHelper {
  DatabaseHelper({
    required this._config,
    this._customDatabasePath,
  });

  final AppConfig _config;
  final String? _customDatabasePath;

  Database? _database;
  String? _resolvedPath;
  static bool _ffiInitialized = false;

  /// Inicializa `sqflite_common_ffi` **somente** no desktop Windows.
  static void ensurePlatformFactoryInitialized() {
    if (PlatformUtils.isWindowsDesktop && !_ffiInitialized) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      _ffiInitialized = true;
    }
  }

  Future<Database> get database async {
    final current = _database;
    if (current != null && current.isOpen) return current;
    _database = await _openDatabase();
    return _database!;
  }

  Future<String> get databasePath async {
    if (_resolvedPath != null) return _resolvedPath!;
    if (_customDatabasePath != null) {
      _resolvedPath = _customDatabasePath;
      return _resolvedPath!;
    }

    if (PlatformUtils.isWindowsDesktop) {
      final supportDir = await getApplicationSupportDirectory();
      final dbDir = Directory(p.join(supportDir.path, 'database'));
      if (!await dbDir.exists()) {
        await dbDir.create(recursive: true);
      }
      _resolvedPath = p.join(dbDir.path, _config.dbFileName);
    } else {
      final dbDirPath = await getDatabasesPath();
      _resolvedPath = p.join(dbDirPath, _config.dbFileName);
    }
    return _resolvedPath!;
  }

  Future<Database> _openDatabase() async {
    ensurePlatformFactoryInitialized();
    final path = await databasePath;
    try {
      return await openDatabase(
        path,
        version: DatabaseMigrations.currentVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await DatabaseMigrations.createV1Schema(db);
          await DatabaseMigrations.upgradeV1ToV2(db);
          await DatabaseMigrations.upgradeV2ToV3(db);
          await DatabaseMigrations.upgradeV3ToV4(db);
          await DatabaseMigrations.seedInitialData(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          await db.transaction((txn) async {
            // sqflite permite raw/execute direto no db fora de callbacks conflitantes;
            // em migrações DDL dentro de onUpgrade no SQLite, usamos o executor da transação.
            await _runMigrationsOnExecutor(txn, oldVersion, newVersion);
          });
        },
        onOpen: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
          try {
            await db.rawQuery('PRAGMA journal_mode = WAL');
          } catch (_) {
            // Fallback silencioso caso o ambiente não suporte WAL.
          }
        },
      );
    } catch (e) {
      throw DatabaseAppException(
        'Não foi possível abrir o banco de dados local.',
        cause: e,
      );
    }
  }

  Future<void> _runMigrationsOnExecutor(
    Transaction txn,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2 && newVersion >= 2) {
      final setorCols = await txn.rawQuery('PRAGMA table_info(setores)');
      if (!setorCols.any((r) => r['name'] == 'responsavel_matricula')) {
        await txn.execute(
          'ALTER TABLE setores ADD COLUMN responsavel_matricula TEXT',
        );
      }
      final lancCols = await txn.rawQuery('PRAGMA table_info(lancamentos)');
      if (!lancCols.any((r) => r['name'] == 'categoria')) {
        await txn.execute('ALTER TABLE lancamentos ADD COLUMN categoria TEXT');
      }
      if (!lancCols.any((r) => r['name'] == 'observacao')) {
        await txn.execute('ALTER TABLE lancamentos ADD COLUMN observacao TEXT');
      }

      await txn.execute('''
        CREATE TABLE IF NOT EXISTS comprovantes (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          lancamento_id INTEGER NOT NULL,
          nome_original TEXT NOT NULL,
          caminho_arquivo TEXT NOT NULL,
          tipo_arquivo TEXT NOT NULL CHECK (tipo_arquivo IN ('imagem', 'pdf')),
          sha256 TEXT NOT NULL,
          tamanho_bytes INTEGER NOT NULL CHECK (tamanho_bytes >= 0),
          criado_em TEXT NOT NULL,
          FOREIGN KEY (lancamento_id) REFERENCES lancamentos (id) ON DELETE CASCADE
        )
      ''');

      await txn.execute('''
        CREATE TABLE IF NOT EXISTS auditoria_logs (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          tabela TEXT NOT NULL,
          registro_id INTEGER,
          acao TEXT NOT NULL,
          resumo TEXT NOT NULL,
          criado_em TEXT NOT NULL
        )
      ''');

      await txn.execute(
        'CREATE INDEX IF NOT EXISTS idx_lancamentos_setor_data '
        'ON lancamentos (setor_id, data_movimento)',
      );
      await txn.execute(
        'CREATE INDEX IF NOT EXISTS idx_lancamentos_fonte_data '
        'ON lancamentos (fonte_id, data_movimento)',
      );
      await txn.execute(
        'CREATE INDEX IF NOT EXISTS idx_lancamentos_data '
        'ON lancamentos (data_movimento)',
      );
      await txn.execute(
        'CREATE INDEX IF NOT EXISTS idx_comprovantes_lancamento '
        'ON comprovantes (lancamento_id)',
      );
      await txn.execute(
        'CREATE INDEX IF NOT EXISTS idx_auditoria_criado_em '
        'ON auditoria_logs (criado_em DESC)',
      );
    }

    if (oldVersion < 3 && newVersion >= 3) {
      await txn.execute('''
        CREATE TABLE IF NOT EXISTS configuracoes (
          chave TEXT PRIMARY KEY,
          valor TEXT NOT NULL
        )
      ''');
    }

    if (oldVersion < 4 && newVersion >= 4) {
      await txn.execute(DatabaseMigrations.createInstituicaoConfigTable);
    }
  }

  /// Força checkpoint do WAL e fecha o banco para operações de restauração segura.
  Future<void> close() async {
    final current = _database;
    if (current != null && current.isOpen) {
      try {
        await current.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      } catch (_) {
        // Ignora se não estiver em WAL.
      }
      await current.close();
    }
    _database = null;
  }

  /// Cria uma cópia consistente do SQLite em [destinationPath] sem corrupção de WAL.
  Future<void> exportConsistentSnapshot(String destinationPath) async {
    final db = await database;
    final destFile = File(destinationPath);
    if (await destFile.exists()) {
      await destFile.delete();
    }

    try {
      await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
      final escaped = destinationPath.replaceAll("'", "''");
      await db.execute("VACUUM INTO '$escaped'");
    } catch (_) {
      // Fallback para versões antigas do SQLite sem VACUUM INTO.
      final srcPath = await databasePath;
      await close();
      await File(srcPath).copy(destinationPath);
      await database;
    }
  }

  /// Restaura um arquivo SQLite validado substituindo o banco atual com backup prévio.
  Future<void> replaceDatabaseFile(String sourceBackupPath) async {
    final sourceFile = File(sourceBackupPath);
    if (!await sourceFile.exists()) {
      throw const FileOperationException('Arquivo de backup não encontrado.');
    }

    final targetPath = await databasePath;
    await close();

    final safetyBackup = '$targetPath.pre_restore.bak';
    final targetFile = File(targetPath);

    try {
      if (await targetFile.exists()) {
        await targetFile.copy(safetyBackup);
      }

      // Remove arquivos auxiliares WAL/SHM antigos para evitar divergência.
      for (final suffix in ['-wal', '-shm', '-journal']) {
        final aux = File('$targetPath$suffix');
        if (await aux.exists()) {
          await aux.delete();
        }
      }

      await sourceFile.copy(targetPath);

      // Reabre e executa integrity_check + migrações caso o backup seja v1.
      final reopened = await database;
      final check = await reopened.rawQuery('PRAGMA integrity_check');
      final status = check.first.values.first?.toString().toLowerCase();
      if (status != 'ok') {
        throw DatabaseAppException(
          'Falha na verificação de integridade do backup: $status',
        );
      }
    } catch (e) {
      await close();
      final safetyFile = File(safetyBackup);
      if (await safetyFile.exists()) {
        await safetyFile.copy(targetPath);
      }
      if (e is AppException) rethrow;
      throw DatabaseAppException(
        'Erro ao restaurar o banco de dados. O banco anterior foi preservado.',
        cause: e,
      );
    } finally {
      final safetyFile = File(safetyBackup);
      if (await safetyFile.exists()) {
        await safetyFile.delete();
      }
    }
  }

  /// Valida rapidamente se um arquivo é um SQLite válido do sistema antes de restaurar.
  static Future<bool> isValidBackupFile(String filePath) async {
    ensurePlatformFactoryInitialized();
    Database? tempDb;
    try {
      tempDb = await openReadOnlyDatabase(filePath);
      final check = await tempDb.rawQuery('PRAGMA integrity_check');
      if (check.isEmpty ||
          check.first.values.first?.toString().toLowerCase() != 'ok') {
        return false;
      }
      final tables = await tempDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name IN ('setores', 'fontes', 'lancamentos')",
      );
      return tables.length == 3;
    } catch (_) {
      return false;
    } finally {
      await tempDb?.close();
    }
  }
}
