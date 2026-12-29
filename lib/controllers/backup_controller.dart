import 'package:signals_flutter/signals_flutter.dart';

import '../models/auditoria_registro.dart';
import '../repositories/auditoria_repository.dart';
import '../services/backup_service.dart';

class BackupController {
  BackupController(this._backupService, this._auditoriaRepository);

  final BackupService _backupService;
  final AuditoriaRepository _auditoriaRepository;

  final backups = signal<List<BackupInfo>>([]);
  final logsAuditoria = signal<List<AuditoriaRegistro>>([]);
  final carregando = signal<bool>(false);
  final mensagemSucesso = signal<String?>(null);
  final erro = signal<String?>(null);

  Future<void> carregar() async {
    carregando.value = true;
    erro.value = null;
    try {
      backups.value = await _backupService.listarBackupsLocais();
      logsAuditoria.value = await _auditoriaRepository.listarRecentes(limite: 80);
    } catch (e) {
      erro.value = e.toString();
    } finally {
      carregando.value = false;
    }
  }

  Future<void> criarBackupLocal() async {
    carregando.value = true;
    erro.value = null;
    mensagemSucesso.value = null;
    try {
      final info = await _backupService.criarBackupLocal();
      await _auditoriaRepository.registrar(
        tabela: 'sistema',
        registroId: null,
        acao: 'BACKUP',
        resumo: 'Backup local criado: ${info.nomeArquivo} (${info.tamanhoFormatado})',
      );
      mensagemSucesso.value = 'Backup criado com sucesso: ${info.nomeArquivo}';
      await carregar();
    } catch (e) {
      erro.value = e.toString();
    } finally {
      carregando.value = false;
    }
  }

  Future<void> exportarBackupExterno() async {
    carregando.value = true;
    erro.value = null;
    mensagemSucesso.value = null;
    try {
      final destino = await _backupService.exportarBackupParaDestinoUsuario();
      if (destino != null) {
        await _auditoriaRepository.registrar(
          tabela: 'sistema',
          registroId: null,
          acao: 'EXPORT_BACKUP',
          resumo: 'Backup exportado para: $destino',
        );
        mensagemSucesso.value = 'Backup exportado para: $destino';
      }
      await carregar();
    } catch (e) {
      erro.value = e.toString();
    } finally {
      carregando.value = false;
    }
  }

  Future<bool> restaurarBackupExterno() async {
    carregando.value = true;
    erro.value = null;
    mensagemSucesso.value = null;
    try {
      final restaurado = await _backupService.restaurarDeArquivoSelecionado();
      if (restaurado) {
        await _auditoriaRepository.registrar(
          tabela: 'sistema',
          registroId: null,
          acao: 'RESTORE_BACKUP',
          resumo: 'Banco de dados restaurado a partir de arquivo externo.',
        );
        mensagemSucesso.value =
            'Backup restaurado e validado com sucesso! Dados recarregados.';
        await carregar();
      }
      return restaurado;
    } catch (e) {
      erro.value = e.toString();
      return false;
    } finally {
      carregando.value = false;
    }
  }

  Future<bool> restaurarBackupLocal(BackupInfo backup) async {
    carregando.value = true;
    erro.value = null;
    mensagemSucesso.value = null;
    try {
      await _backupService.restaurarDeCaminho(backup.caminho);
      await _auditoriaRepository.registrar(
        tabela: 'sistema',
        registroId: null,
        acao: 'RESTORE_BACKUP',
        resumo: 'Banco restaurado a partir de backup local: ${backup.nomeArquivo}',
      );
      mensagemSucesso.value =
          'Backup "${backup.nomeArquivo}" restaurado com sucesso!';
      await carregar();
      return true;
    } catch (e) {
      erro.value = e.toString();
      return false;
    } finally {
      carregando.value = false;
    }
  }
}

