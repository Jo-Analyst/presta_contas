import 'package:flutter/material.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../controllers/lancamentos_controller.dart';
import '../core/di/service_locator.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/currency_utils_br.dart';
import '../core/utils/date_utils_br.dart';
import '../widgets/adaptive_scrollbar.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/resumo_saldo_card.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.onIrParaLancamentos,
    required this.onIrParaRelatorios,
  });

  final VoidCallback onIrParaLancamentos;
  final void Function(int? setorId) onIrParaRelatorios;

  @override
  Widget build(BuildContext context) {
    final ctrl = getIt<LancamentosController>();
    final scrollCtrl = ScrollController();

    return SignalBuilder(
      builder: (context) {
      final carregando = ctrl.carregando.value;
      final resumo = ctrl.resumoPeriodo.value;
      final setores = ctrl.resumoSetoresDashboard.value;
      final inicio = ctrl.filtroInicio.value;
      final fim = ctrl.filtroFim.value;
      final erro = ctrl.erro.value;

      final agora = DateTime.now();
      final inicioMes = DateUtilsBr.startOfMonth(agora.year, agora.month);
      final fimMes = DateUtilsBr.endOfMonth(agora.year, agora.month);
      final isMesAtual = DateUtilsBr.toIso(inicio) == DateUtilsBr.toIso(inicioMes) &&
          DateUtilsBr.toIso(fim) == DateUtilsBr.toIso(fimMes);
      final inicioAno = DateUtilsBr.startOfYear(agora.year);
      final fimAno = DateUtilsBr.endOfYear(agora.year);
      final isAnoAtual = DateUtilsBr.toIso(inicio) == DateUtilsBr.toIso(inicioAno) &&
          DateUtilsBr.toIso(fim) == DateUtilsBr.toIso(fimAno);

      return AdaptiveScrollbar(
        controller: scrollCtrl,
        child: ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Resumo financeiro por setor',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      'Período: ${DateUtilsBr.formatIntervaloBr(inicio, fim)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      style: isMesAtual
                          ? OutlinedButton.styleFrom(
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
                              side: BorderSide(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            )
                          : null,
                      onPressed: ctrl.aplicarPeriodoMesAtual,
                      icon: const Icon(Icons.calendar_view_month, size: 18),
                      label: const Text('Mês atual'),
                    ),
                    OutlinedButton.icon(
                      style: isAnoAtual
                          ? OutlinedButton.styleFrom(
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
                              side: BorderSide(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            )
                          : null,
                      onPressed: ctrl.aplicarPeriodoAnoAtual,
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: const Text('Ano atual'),
                    ),
                    FilledButton.icon(
                      onPressed: () => onIrParaRelatorios(null),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: const Text('Relatório Geral'),
                    ),
                  ],
                ),
              ],
            ),
            if (erro != null) ...[
              const SizedBox(height: 12),
              MaterialBanner(
                backgroundColor:
                    Theme.of(context).colorScheme.errorContainer,
                content: Text(erro),
                actions: [
                  TextButton(
                    onPressed: () => ctrl.erro.value = null,
                    child: const Text('Fechar'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            ResumoSaldoGrid(resumo: resumo),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Saldos e movimentações por setor',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onIrParaLancamentos,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text('Ver lançamentos'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (carregando && setores.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (setores.isEmpty)
              const EmptyStateWidget(
                icon: Icons.account_tree_outlined,
                titulo: 'Nenhum setor ativo',
                mensagem:
                    'Cadastre ao menos um setor em Cadastros para iniciar a prestação de contas.',
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth >= 1000
                      ? 3
                      : (constraints.maxWidth >= 650 ? 2 : 1);
                  if (crossAxisCount == 1) {
                    return Column(
                      children: setores
                          .map(
                            (g) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _SetorDashboardCard(
                                sigla: g.setor.sigla,
                                nome: g.setor.nome,
                                responsavel: g.setor.responsavelNome,
                                entradas: g.resumo.totalEntradasCentavos,
                                saidas: g.resumo.totalSaidasCentavos,
                                saldoAnterior: g.resumo.saldoAnteriorCentavos,
                                saldoFinal: g.resumo.saldoFinalCentavos,
                                onEmitirRelatorio: () =>
                                    onIrParaRelatorios(g.setor.id),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  }
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: setores.map((g) {
                      final width =
                          (constraints.maxWidth - 12 * (crossAxisCount - 1)) /
                              crossAxisCount;
                      return SizedBox(
                        width: width,
                        child: _SetorDashboardCard(
                          sigla: g.setor.sigla,
                          nome: g.setor.nome,
                          responsavel: g.setor.responsavelNome,
                          entradas: g.resumo.totalEntradasCentavos,
                          saidas: g.resumo.totalSaidasCentavos,
                          saldoAnterior: g.resumo.saldoAnteriorCentavos,
                          saldoFinal: g.resumo.saldoFinalCentavos,
                          onEmitirRelatorio: () =>
                              onIrParaRelatorios(g.setor.id),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
          ],
        ),
      );
    });
  }
}

class _SetorDashboardCard extends StatelessWidget {
  const _SetorDashboardCard({
    required this.sigla,
    required this.nome,
    required this.responsavel,
    required this.entradas,
    required this.saidas,
    required this.saldoAnterior,
    required this.saldoFinal,
    required this.onEmitirRelatorio,
  });

  final String sigla;
  final String nome;
  final String responsavel;
  final int entradas;
  final int saidas;
  final int saldoAnterior;
  final int saldoFinal;
  final VoidCallback onEmitirRelatorio;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Chip(
                  label: Text(
                    sigla,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: scheme.secondaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Responsável: $responsavel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const Divider(height: 18),
            _linhaValor('Saldo anterior', saldoAnterior, scheme.onSurface),
            _linhaValor('Entradas', entradas, AppTheme.entradaColor),
            _linhaValor('Saídas', saidas, AppTheme.saidaColor),
            const SizedBox(height: 4),
            _linhaValor(
              'Saldo final',
              saldoFinal,
              saldoFinal < 0 ? AppTheme.saldoNegativoColor : scheme.primary,
              bold: true,
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onEmitirRelatorio,
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                label: const Text('PDF do setor'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linhaValor(
    String label,
    int centavos,
    Color cor, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
          Text(
            CurrencyUtilsBr.formatCentavos(centavos),
            style: TextStyle(
              fontSize: 12.5,
              color: cor,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
