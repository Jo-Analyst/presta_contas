import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/config/app_config.dart';
import '../core/database/database_helper.dart';
import '../core/errors/app_exception.dart';
import '../core/utils/date_utils_br.dart';

class BackupInfo {
  const BackupInfo({
    required this.caminho,
    required this.nomeArquivo,
    required this.tamanhoBytes,
    required this.modificadoEm,
    required this.sha256,
  });

  final String caminho;
  final String nomeArquivo;
  final int tamanhoBytes;
  final DateTime modificadoEm;
  final String? sha256;

  String get tamanhoFormatado {
    if (tamanhoBytes < 1024) return '$tamanhoBytes B';
    if (tamanhoBytes < 1024 * 1024) {
      return '${(tamanhoBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(tamanhoBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

/// Serviço de backup/restauração consistente do SQLite com checksum SHA-256.
class BackupService {
  BackupService(this._dbHelper, this._config);

  final DatabaseHelper _dbHelper;
  final AppConfig _config;

  Future<Directory> getBackupDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(supportDir.path, _config.backupDirName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Gera nome seguro de backup usando `dd-MM-yyyy_HHmm` (nunca `/`).
  String gerarNomeBackup({DateTime? agora}) {
    final stamp = DateUtilsBr.toFileDateTime(agora ?? DateTime.now());
    return 'backup_cras_$stamp.db';
  }

  /// Cria backup local consistente com arquivo de verificação `.sha256`.
  Future<BackupInfo> criarBackupLocal() async {
    try {
      final dir = await getBackupDirectory();
      final nome = gerarNomeBackup();
      final destino = p.join(dir.path, nome);

      await _dbHelper.exportConsistentSnapshot(destino);

      final file = File(destino);
      final bytes = await file.readAsBytes();
      final hash = sha256.convert(bytes).toString();
      await File('$destino.sha256').writeAsString('$hash  $nome\n', flush: true);

      final stat = await file.stat();
      return BackupInfo(
        caminho: destino,
        nomeArquivo: nome,
        tamanhoBytes: stat.size,
        modificadoEm: stat.modified,
        sha256: hash,
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw FileOperationException(
        'Não foi possível gerar o backup do banco de dados.',
        cause: e,
      );
    }
  }

  /// Exporta uma cópia do banco para pasta/arquivo escolhido pelo usuário.
  Future<String?> exportarBackupParaDestinoUsuario() async {
    try {
      final nome = gerarNomeBackup();
      final backupLocal = await criarBackupLocal();
      final bytes = await File(backupLocal.caminho).readAsBytes();

      final outputUri = await FilePicker.saveFile(
        dialogTitle: 'Exportar backup Presta Contas',
        fileName: nome,
        mimeType: 'application/x-sqlite3',
        bytes: bytes,
      );

      if (outputUri == null) return null;

      if (outputUri.scheme == 'file') {
        final outputPath = outputUri.toFilePath();
        final destFile = File(outputPath);
        if (!await destFile.exists() || (await destFile.length()) == 0) {
          await destFile.writeAsBytes(bytes, flush: true);
        }

        if (backupLocal.sha256 != null) {
          try {
            await File('$outputPath.sha256').writeAsString(
              '${backupLocal.sha256}  ${p.basename(outputPath)}\n',
              flush: true,
            );
          } catch (_) {
            // Alguns provedores externos não permitem criar arquivo vizinho.
          }
        }
        return outputPath;
      }

      return outputUri.toString();
    } on AppException {
      rethrow;
    } catch (e) {
      throw FileOperationException(
        'Falha ao exportar backup para o destino selecionado.',
        cause: e,
      );
    }
  }

  /// Lista backups locais em ordem decrescente de data.
  Future<List<BackupInfo>> listarBackupsLocais() async {
    final dir = await getBackupDirectory();
    final entities = await dir.list().toList();
    final itens = <BackupInfo>[];

    for (final entity in entities) {
      if (entity is! File || !entity.path.toLowerCase().endsWith('.db')) {
        continue;
      }
      final stat = await entity.stat();
      String? hash;
      final hashFile = File('${entity.path}.sha256');
      if (await hashFile.exists()) {
        final content = (await hashFile.readAsString()).trim();
        if (content.isNotEmpty) {
          hash = content.split(RegExp(r'\s+')).first;
        }
      }
      itens.add(
        BackupInfo(
          caminho: entity.path,
          nomeArquivo: p.basename(entity.path),
          tamanhoBytes: stat.size,
          modificadoEm: stat.modified,
          sha256: hash,
        ),
      );
    }

    itens.sort((a, b) => b.modificadoEm.compareTo(a.modificadoEm));
    return itens;
  }

  /// Seleciona um arquivo `.db` externo e restaura após validação de integridade.
  Future<bool> restaurarDeArquivoSelecionado() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Selecionar arquivo de backup (.db)',
      type: FileType.custom,
      allowedExtensions: ['db'],
    );
    if (picked == null) return false;
    final path = picked.path;
    if (path == null || path.isEmpty) {
      throw const FileOperationException(
        'Não foi possível acessar o arquivo de backup selecionado.',
      );
    }
    await restaurarDeCaminho(path);
    return true;
  }

  /// Valida esquema/integridade SQLite (e SHA-256 se presente) antes de substituir o banco.
  Future<void> restaurarDeCaminho(String backupPath) async {
    final file = File(backupPath);
    if (!await file.exists()) {
      throw const FileOperationException('Arquivo de backup não encontrado.');
    }

    final hashFile = File('$backupPath.sha256');
    if (await hashFile.exists()) {
      final expected =
          (await hashFile.readAsString()).trim().split(RegExp(r'\s+')).first;
      final bytes = await file.readAsBytes();
      final actual = sha256.convert(bytes).toString();
      if (expected.isNotEmpty && actual.toLowerCase() != expected.toLowerCase()) {
        throw const ValidationException(
          'Checksum SHA-256 divergente! O arquivo de backup pode estar corrompido ou alterado.',
        );
      }
    }

    final valido = await DatabaseHelper.isValidBackupFile(backupPath);
    if (!valido) {
      throw const ValidationException(
        'O arquivo selecionado não é um backup válido do PrestaContas.',
      );
    }

    await _dbHelper.replaceDatabaseFile(backupPath);
  }
}
