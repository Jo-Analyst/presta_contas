import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../controllers/fontes_controller.dart';
import '../controllers/relatorio_controller.dart';
import '../controllers/setores_controller.dart';
import '../core/di/service_locator.dart';
import '../core/utils/date_utils_br.dart';
import '../models/tipo_periodo.dart';
import '../widgets/adaptive_scrollbar.dart';
import '../widgets/date_field_br.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/resumo_saldo_card.dart';

class RelatoriosPage extends StatelessWidget {
  const RelatoriosPage({super.key});

  @override
  Widget build(BuildContext context) {
    final relCtrl = getIt<RelatorioController>();
    final setoresCtrl = getIt<SetoresController>();
    final fontesCtrl = getIt<FontesController>();
    final scrollCtrl = ScrollController();

    final anoAtual = DateTime.now().year;
    final anos = List.generate(12, (i) => anoAtual + 1 - i);
    const meses = [
      (1, 'Janeiro'),
      (2, 'Fevereiro'),
      (3, 'Março'),
      (4, 'Abril'),
      (5, 'Maio'),
      (6, 'Junho'),
      (7, 'Julho'),
      (8, 'Agosto'),
      (9, 'Setembro'),
      (10, 'Outubro'),
      (11, 'Novembro'),
      (12, 'Dezembro'),
    ];

    return SignalBuilder(
      builder: (context) {
      final filtro = relCtrl.filtro.value;
      final previa = relCtrl.dadosPrevia.value;
      final pdfBytes = relCtrl.pdfBytes.value;
      final nomeArquivo = relCtrl.nomeArquivo.value;
      final carregando = relCtrl.carregando.value;
      final erro = relCtrl.erro.value;
      final setores = setoresCtrl.setores.value;
      final fontes = fontesCtrl.fontes.value;

      return AdaptiveScrollbar(
        controller: scrollCtrl,
        child: ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Filtros da Prestação de Contas (PDF)',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: 260,
                          child: DropdownButtonFormField<int?>(
                            key: ValueKey('rel_setor_${filtro.setorId}'),
                            initialValue: filtro.setorId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Setor (individual ou consolidado)',
                            ),
                            items: [
                              const DropdownMenuItem<int?>(
                                value: null,
                                child: Text(
                                  'Consolidado Geral (todos os setores)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              ...setores.map(
                                (s) => DropdownMenuItem<int?>(
                                  value: s.id,
                                  child: Text(
                                    s.rotuloExibicao,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              relCtrl.atualizarFiltro(
                                filtro.copyWith(
                                  setorId: v,
                                  limparSetor: v == null,
                                ),
                              );
                              relCtrl.atualizarPrevia();
                            },
                          ),
                        ),
                        SizedBox(
                          width: 240,
                          child: DropdownButtonFormField<int?>(
                            key: ValueKey('rel_fonte_${filtro.fonteId}'),
                            initialValue: filtro.fonteId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Fonte de Recurso',
                            ),
                            items: [
                              const DropdownMenuItem<int?>(
                                value: null,
                                child: Text(
                                  'Todas as fontes',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              ...fontes.map(
                                (f) => DropdownMenuItem<int?>(
                                  value: f.id,
                                  child: Text(
                                    f.rotuloExibicao,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              relCtrl.atualizarFiltro(
                                filtro.copyWith(
                                  fonteId: v,
                                  limparFonte: v == null,
                                ),
                              );
                              relCtrl.atualizarPrevia();
                            },
                          ),
                        ),
                        SizedBox(
                          width: 190,
                          child: DropdownButtonFormField<TipoPeriodo>(
                            key: ValueKey('rel_tipo_${filtro.tipoPeriodo}'),
                            initialValue: filtro.tipoPeriodo,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Tipo de Período',
                            ),
                            items: TipoPeriodo.values
                                .map(
                                  (tp) => DropdownMenuItem(
                                    value: tp,
                                    child: Text(
                                      tp.label,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v == null) return;
                              relCtrl.atualizarFiltro(
                                filtro.copyWith(tipoPeriodo: v),
                              );
                              relCtrl.atualizarPrevia();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (filtro.tipoPeriodo == TipoPeriodo.ano ||
                            filtro.tipoPeriodo == TipoPeriodo.mesAno)
                          SizedBox(
                            width: 130,
                            child: DropdownButtonFormField<int>(
                              key: ValueKey('rel_ano_${filtro.ano}'),
                              initialValue: anos.contains(filtro.ano)
                                  ? filtro.ano
                                  : anos.first,
                              decoration:
                                  const InputDecoration(labelText: 'Ano'),
                              items: anos
                                  .map(
                                    (a) => DropdownMenuItem(
                                      value: a,
                                      child: Text('$a'),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v == null) return;
                                relCtrl.atualizarFiltro(
                                  filtro.copyWith(ano: v),
                                );
                                relCtrl.atualizarPrevia();
                              },
                            ),
                          ),
                        if (filtro.tipoPeriodo == TipoPeriodo.mesAno)
                          SizedBox(
                            width: 170,
                            child: DropdownButtonFormField<int>(
                              key: ValueKey('rel_mes_${filtro.mes}'),
                              initialValue: filtro.mes ?? DateTime.now().month,
                              decoration:
                                  const InputDecoration(labelText: 'Mês'),
                              items: meses
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m.$1,
                                      child: Text(m.$2),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v == null) return;
                                relCtrl.atualizarFiltro(
                                  filtro.copyWith(mes: v),
                                );
                                relCtrl.atualizarPrevia();
                              },
                            ),
                          ),
                        if (filtro.tipoPeriodo == TipoPeriodo.intervalo) ...[
                          SizedBox(
                            width: 175,
                            child: DateFieldBr(
                              label: 'Data inicial',
                              value: filtro.dataInicioCustom ??
                                  DateUtilsBr.startOfMonth(
                                    DateTime.now().year,
                                    DateTime.now().month,
                                  ),
                              onChanged: (d) {
                                final fimAtual = filtro.dataFimCustom ?? d;
                                relCtrl.atualizarFiltro(
                                  filtro.copyWith(
                                    dataInicioCustom: d,
                                    dataFimCustom:
                                        fimAtual.isBefore(d) ? d : fimAtual,
                                  ),
                                );
                                relCtrl.atualizarPrevia();
                              },
                            ),
                          ),
                          SizedBox(
                            width: 175,
                            child: DateFieldBr(
                              label: 'Data final',
                              value: filtro.dataFimCustom ?? DateTime.now(),
                              firstDate: filtro.dataInicioCustom,
                              onChanged: (d) {
                                relCtrl.atualizarFiltro(
                                  filtro.copyWith(dataFimCustom: d),
                                );
                                relCtrl.atualizarPrevia();
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Anexar comprovantes (imagens e PDFs)'),
                      subtitle: const Text(
                        'Inclui páginas adicionais com hash SHA-256 para auditoria.',
                      ),
                      value: filtro.incluirComprovantes,
                      onChanged: (v) {
                        relCtrl.atualizarFiltro(
                          filtro.copyWith(incluirComprovantes: v),
                        );
                        relCtrl.atualizarPrevia();
                      },
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed:
                              carregando ? null : relCtrl.atualizarPrevia,
                          icon: const Icon(Icons.preview_outlined, size: 18),
                          label: const Text('Atualizar prévia'),
                        ),
                        FilledButton.icon(
                          onPressed: carregando || (previa?.isVazio ?? false)
                              ? null
                              : relCtrl.gerarPdf,
                          icon: carregando
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.picture_as_pdf_rounded,
                                  size: 18),
                          label: const Text('Gerar Relatório PDF'),
                        ),
                        if (pdfBytes != null && nomeArquivo != null)
                          FilledButton.tonalIcon(
                            onPressed: () => Printing.sharePdf(
                              bytes: pdfBytes,
                              filename: nomeArquivo,
                            ),
                            icon: const Icon(Icons.share_rounded, size: 18),
                            label: const Text('Compartilhar / Salvar'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (erro != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        erro,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (previa != null && !previa.isVazio) ...[
              const SizedBox(height: 14),
              ResumoSaldoGrid(resumo: previa.resumoGeral),
              const SizedBox(height: 8),
              Text(
                'Encontrado(s) ${previa.totalLancamentos} lançamento(s) em '
                '${previa.grupos.length} setor(es)'
                '${filtro.incluirComprovantes ? " • ${previa.totalComprovantes} comprovante(s)" : ""}.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
            const SizedBox(height: 14),
            if (pdfBytes != null && nomeArquivo != null)
              Card(
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  height: 620,
                  child: PdfPreview(
                    build: (_) async => pdfBytes,
                    pdfFileName: nomeArquivo,
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    canDebug: false,
                  ),
                ),
              )
            else if (previa != null && previa.isVazio)
              const EmptyStateWidget(
                icon: Icons.block_rounded,
                titulo: 'Geração de PDF bloqueada (sem dados)',
                mensagem:
                    'Não há movimentações financeiras para o setor, fonte e período selecionados. Ajuste os filtros para gerar a prestação de contas.',
              ),
          ],
        ),
      );
    });
  }
}
