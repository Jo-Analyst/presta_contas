import 'package:flutter/material.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../controllers/backup_controller.dart';
import '../controllers/theme_controller.dart';
import '../core/config/app_config.dart';
import '../core/di/service_locator.dart';
import '../core/utils/date_utils_br.dart';
import '../core/utils/platform_utils.dart';
import '../services/backup_service.dart';
import '../widgets/adaptive_scrollbar.dart';

class ConfiguracoesPage extends StatelessWidget {
  const ConfiguracoesPage({super.key, required this.onBancoRestaurado});

  final Future<void> Function() onBancoRestaurado;

  Future<void> _confirmarRestauracaoLocal(
    BuildContext context,
    BackupController ctrl,
    BackupInfo backup,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restaurar backup local?'),
        content: Text(
          'O banco atual será substituído por "${backup.nomeArquivo}".\n'
          'Uma cópia de segurança temporária será criada automaticamente durante o processo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final restaurado = await ctrl.restaurarBackupLocal(backup);
      if (restaurado) {
        await onBancoRestaurado();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = getIt<AppConfig>();
    final backupCtrl = getIt<BackupController>();
    final themeCtrl = getIt<ThemeController>();
    final scrollCtrl = ScrollController();

    return SignalBuilder(
      builder: (context) {
        final themeMode = themeCtrl.mode.value;
        final backups = backupCtrl.backups.value;
        final logs = backupCtrl.logsAuditoria.value;
        final carregando = backupCtrl.carregando.value;
        final erro = backupCtrl.erro.value;
        final sucesso = backupCtrl.mensagemSucesso.value;

        return AdaptiveScrollbar(
          controller: scrollCtrl,
          child: ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(16),
            children: [
              if (erro != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    erro,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
              if (sucesso != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    sucesso,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aparência',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Escolha o tema do aplicativo. A preferência é salva '
                        'neste dispositivo e vale para Android e Windows.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text('Sistema'),
                            icon: Icon(Icons.brightness_auto_outlined),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text('Claro'),
                            icon: Icon(Icons.light_mode_outlined),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text('Escuro'),
                            icon: Icon(Icons.dark_mode_outlined),
                          ),
                        ],
                        selected: {themeMode},
                        onSelectionChanged: (selecao) =>
                            themeCtrl.definir(selecao.first),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Backup e Restauração',
                        // 'Backup e Restauração (SQLite)',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Gera snapshots consistentes com VACUUM INTO e verificação SHA-256. '
                        'Nomes de arquivo usam dd-MM-yyyy_HHmm (sem barras).',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: carregando
                                ? null
                                : backupCtrl.criarBackupLocal,
                            icon: const Icon(Icons.backup_rounded, size: 18),
                            label: const Text('Criar backup local'),
                          ),
                          OutlinedButton.icon(
                            onPressed: carregando
                                ? null
                                : backupCtrl.exportarBackupExterno,
                            icon: const Icon(Icons.download_rounded, size: 18),
                            label: const Text('Exportar (.db)'),
                          ),
                          OutlinedButton.icon(
                            onPressed: carregando
                                ? null
                                : () async {
                                    final ok = await backupCtrl
                                        .restaurarBackupExterno();
                                    if (ok) await onBancoRestaurado();
                                  },
                            icon: const Icon(Icons.restore_rounded, size: 18),
                            label: const Text('Restaurar arquivo (.db)'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (backups.isEmpty)
                        const Text('Nenhum backup local salvo ainda.')
                      else
                        ...backups
                            .take(8)
                            .map(
                              (b) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.storage_rounded),
                                title: Text(b.nomeArquivo),
                                subtitle: Text(
                                  '${DateUtilsBr.toBrDateTime(b.modificadoEm)} • ${b.tamanhoFormatado}'
                                  '${b.sha256 != null ? " • SHA-256: ${b.sha256!.substring(0, 12)}..." : ""}',
                                ),
                                trailing: TextButton(
                                  onPressed: carregando
                                      ? null
                                      : () => _confirmarRestauracaoLocal(
                                          context,
                                          backupCtrl,
                                          b,
                                        ),
                                  child: const Text('Restaurar'),
                                ),
                              ),
                            ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Configuração Institucional',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      _infoLinha('Órgão', config.orgaoNome),
                      _infoLinha('Unidade', config.unidadeNome),
                      _infoLinha('Município/UF', config.municipioUf),
                      _infoLinha('CNPJ', config.cnpjOrgao),
                      _infoLinha(
                        'Dispositivo',
                        PlatformUtils.isWindowsDesktop
                            ? 'Windows Desktop'
                            : 'Android',
                      ),
                      // _infoLinha(
                      //   'Arquivo .env',
                      //   config.envLoaded
                      //       ? 'Carregado externamente'
                      //       : 'Usando .env.example / padrões seguros',
                      // ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sobre',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      // Center(
                      //   child: Icon(
                      //     Icons.account_balance_rounded,
                      //     size: 44,
                      //     color: Theme.of(context).colorScheme.primary,
                      //   ),
                      // ),
                      // const SizedBox(height: 8),
                      // Center(
                      //   child: Text(
                      //     'PrestaContas',
                      //     style: Theme.of(context).textTheme.titleMedium
                      //         ?.copyWith(fontWeight: FontWeight.w800),
                      //   ),
                      // ),
                      Center(
                        child: Image.asset(
                          'assets/images/icon_logo_desc.png',
                          width: 200,
                          height: 200,
                        ),
                      ),
                      Center(
                        child: Text(
                          'Prestação de Contas por Setor',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _infoLinha('Versão', '0.1.0'),
                      _infoLinha(
                        'Descrição',
                        'Aplicativo de prestação de contas por setor para a '
                            'Promoção Social: lançamentos financeiros por setor e fonte '
                            'de recurso, comprovantes, relatórios em PDF e '
                            'backup local.',
                      ),
                      _infoLinha('Desenvolvedor', 'Joelmir Rogério Carvalho'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trilha de Auditoria Recente (${logs.length})',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      if (logs.isEmpty)
                        const Text('Sem eventos registrados ainda.')
                      else
                        ...logs
                            .take(30)
                            .map(
                              (log) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Chip(
                                  label: Text(
                                    log.acao,
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                                title: Text(log.resumo),
                                subtitle: Text(
                                  '${DateUtilsBr.isoDateTimeToBr(log.criadoEm)} • ${log.tabela}',
                                ),
                              ),
                            ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _infoLinha(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
