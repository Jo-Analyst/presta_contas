import 'package:flutter/material.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../controllers/fontes_controller.dart';
import '../controllers/lancamentos_controller.dart';
import '../controllers/setores_controller.dart';
import '../core/di/service_locator.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/currency_utils_br.dart';
import '../core/utils/platform_utils.dart';
import '../models/lancamento.dart';
import '../models/tipo_movimento.dart';
import '../widgets/adaptive_scrollbar.dart';
import '../widgets/date_field_br.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/resumo_saldo_card.dart';
import 'lancamento_form_dialog.dart';

class LancamentosPage extends StatefulWidget {
  const LancamentosPage({super.key});

  @override
  State<LancamentosPage> createState() => _LancamentosPageState();
}

class _LancamentosPageState extends State<LancamentosPage> {
  final _buscaCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  late final LancamentosController _ctrl;
  late final SetoresController _setoresCtrl;
  late final FontesController _fontesCtrl;

  @override
  void initState() {
    super.initState();
    _ctrl = getIt<LancamentosController>();
    _setoresCtrl = getIt<SetoresController>();
    _fontesCtrl = getIt<FontesController>();
    _buscaCtrl.text = _ctrl.busca.value;
  }

  @override
  void dispose() {
    _buscaCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _abrirFormulario([Lancamento? item]) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => LancamentoFormDialog(lancamento: item),
    );
  }

  Future<void> _confirmarExclusao(Lancamento item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir lançamento?'),
        content: Text(
          'Deseja excluir "${item.descricao}" (${CurrencyUtilsBr.formatCentavos(item.valorCentavos)} em ${item.dataMovimentoBr})?\n\n'
          'Os comprovantes vinculados também serão removidos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _ctrl.excluir(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo lançamento'),
      ),
      body: SignalBuilder(
        builder: (context) {
          final lista = _ctrl.lancamentos.value;
          final resumo = _ctrl.resumoPeriodo.value;
          final carregando = _ctrl.carregando.value;
          final setores = _setoresCtrl.setores.value;
          final fontes = _fontesCtrl.fontes.value;
          final filtroSetor = _ctrl.filtroSetorId.value;
          final filtroFonte = _ctrl.filtroFonteId.value;
          final filtroTipo = _ctrl.filtroTipo.value;
          final inicio = _ctrl.filtroInicio.value;
          final fim = _ctrl.filtroFim.value;

          return AdaptiveScrollbar(
            controller: _scrollCtrl,
            child: ListView(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 16, 25, 88),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SizedBox(
                              width: 220,
                              child: DropdownButtonFormField<int?>(
                                key: ValueKey('setor_$filtroSetor'),
                                initialValue: filtroSetor,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Setor',
                                ),
                                items: [
                                  const DropdownMenuItem<int?>(
                                    value: null,
                                    child: Text(
                                      'Todos os setores',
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
                                  _ctrl.filtroSetorId.value = v;
                                  _ctrl.carregar();
                                },
                              ),
                            ),
                            SizedBox(
                              width: 220,
                              child: DropdownButtonFormField<int?>(
                                key: ValueKey('fonte_$filtroFonte'),
                                initialValue: filtroFonte,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Fonte',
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
                                  _ctrl.filtroFonteId.value = v;
                                  _ctrl.carregar();
                                },
                              ),
                            ),
                            SizedBox(
                              width: 150,
                              child: DropdownButtonFormField<TipoMovimento?>(
                                key: ValueKey('tipo_$filtroTipo'),
                                initialValue: filtroTipo,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Tipo',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: null,
                                    child: Text(
                                      'Todos',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: TipoMovimento.entrada,
                                    child: Text(
                                      'Entrada',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: TipoMovimento.saida,
                                    child: Text(
                                      'Saída',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                                onChanged: (v) {
                                  _ctrl.filtroTipo.value = v;
                                  _ctrl.carregar();
                                },
                              ),
                            ),
                            SizedBox(
                              width: 165,
                              child: DateFieldBr(
                                label: 'Início',
                                value: inicio,
                                onChanged: (d) {
                                  _ctrl.filtroInicio.value = d;
                                  if (_ctrl.filtroFim.value.isBefore(d)) {
                                    _ctrl.filtroFim.value = d;
                                  }
                                  _ctrl.carregar();
                                },
                              ),
                            ),
                            SizedBox(
                              width: 165,
                              child: DateFieldBr(
                                label: 'Fim',
                                value: fim,
                                firstDate: inicio,
                                onChanged: (d) {
                                  _ctrl.filtroFim.value = d;
                                  _ctrl.carregar();
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _buscaCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Buscar descrição, favorecido, doc., categoria, setor ou fonte',
                                  prefixIcon: Icon(Icons.search_rounded),
                                ),
                                onChanged: (v) {
                                  _ctrl.busca.value = v;
                                  _ctrl.carregar();
                                },
                              ),
                            ),
                            // const SizedBox(width: 8),
                            // FilledButton.icon(
                            //   onPressed: () {
                            //     _ctrl.busca.value = _buscaCtrl.text;
                            //     _ctrl.carregar();
                            //   },
                            //   label: const Text('Filtrar'),
                            //   icon: const Icon(Icons.filter_list_rounded),
                            // ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: () {
                                _buscaCtrl.clear();
                                _ctrl.limparFiltros();
                              },
                              label: const Text('Limpar'),
                              icon: const Icon(Icons.clear_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ResumoSaldoGrid(resumo: resumo),
                const SizedBox(height: 14),
                if (carregando && lista.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (lista.isEmpty)
                  EmptyStateWidget(
                    icon: Icons.receipt_long_outlined,
                    titulo: 'Nenhum lançamento no período',
                    mensagem: 'Ajuste os filtros ou cadastre uma nova movimentação financeira.',
                    action: FilledButton.icon(
                      onPressed: () => _abrirFormulario(),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Adicionar lançamento'),
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (PlatformUtils.useDesktopLayout(
                        constraints.maxWidth,
                      )) {
                        return _TabelaLancamentosDesktop(
                          itens: lista,
                          onEditar: _abrirFormulario,
                          onExcluir: _confirmarExclusao,
                        );
                      }
                      return Column(
                        children: lista
                            .map(
                              (l) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _CardLancamentoMobile(
                                  item: l,
                                  onEditar: () => _abrirFormulario(l),
                                  onExcluir: () => _confirmarExclusao(l),
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TabelaLancamentosDesktop extends StatelessWidget {
  const _TabelaLancamentosDesktop({
    required this.itens,
    required this.onEditar,
    required this.onExcluir,
  });

  final List<Lancamento> itens;
  final void Function(Lancamento) onEditar;
  final void Function(Lancamento) onExcluir;

  @override
  Widget build(BuildContext context) {
    final hScroll = ScrollController();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: AdaptiveScrollbar(
        controller: hScroll,
        child: SingleChildScrollView(
          controller: hScroll,
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Data')),
              DataColumn(label: Text('Setor')),
              DataColumn(label: Text('Fonte')),
              DataColumn(label: Text('Descrição')),
              DataColumn(label: Text('Doc.')),
              DataColumn(label: Text('Anexos')),
              DataColumn(label: Text('Valor'), numeric: true),
              DataColumn(label: Text('Ações')),
            ],
            rows: itens.map((item) {
              final cor = item.tipo == TipoMovimento.entrada
                  ? AppTheme.entradaColor
                  : AppTheme.saidaColor;
              final sinal = item.tipo == TipoMovimento.entrada ? '+' : '-';
              return DataRow(
                cells: [
                  DataCell(Text(item.dataMovimentoBr)),
                  DataCell(Text(item.setorSigla ?? '-')),
                  DataCell(Text(item.fonteCodigo ?? '-')),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 300),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(item.descricao, overflow: TextOverflow.ellipsis),
                          if (item.favorecido != null &&
                              item.favorecido!.isNotEmpty)
                            Text(
                              item.favorecido!,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(Text(item.numeroDocumento ?? '-')),
                  DataCell(
                    item.totalComprovantes > 0
                        ? Chip(
                            avatar: const Icon(Icons.attach_file, size: 14),
                            label: Text('${item.totalComprovantes}'),
                            visualDensity: VisualDensity.compact,
                          )
                        : const Text('-'),
                  ),
                  DataCell(
                    Text(
                      '$sinal ${CurrencyUtilsBr.formatCentavos(item.valorCentavos)}',
                      style: TextStyle(color: cor, fontWeight: FontWeight.w700),
                    ),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          mouseCursor: SystemMouseCursors.click,
                          tooltip: 'Editar / Comprovantes',
                          onPressed: () => onEditar(item),
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 19,
                            color: AppTheme.seedColor,
                          ),
                        ),
                        IconButton(
                          mouseCursor: SystemMouseCursors.click,
                          tooltip: 'Excluir',
                          onPressed: () => onExcluir(item),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _CardLancamentoMobile extends StatelessWidget {
  const _CardLancamentoMobile({
    required this.item,
    required this.onEditar,
    required this.onExcluir,
  });

  final Lancamento item;
  final VoidCallback onEditar;
  final VoidCallback onExcluir;

  @override
  Widget build(BuildContext context) {
    final cor = item.tipo == TipoMovimento.entrada
        ? AppTheme.entradaColor
        : AppTheme.saidaColor;
    final sinal = item.tipo == TipoMovimento.entrada ? '+' : '-';

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onEditar,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Chip(
                    label: Text(item.setorSigla ?? '-'),
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 6),
                  Chip(
                    label: Text(item.fonteCodigo ?? '-'),
                    visualDensity: VisualDensity.compact,
                  ),
                  const Spacer(),
                  Text(
                    item.dataMovimentoBr,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                item.descricao,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (item.favorecido != null && item.favorecido!.isNotEmpty)
                Text(
                  'Favorecido: ${item.favorecido}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '$sinal ${CurrencyUtilsBr.formatCentavos(item.valorCentavos)}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: cor,
                    ),
                  ),
                  if (item.totalComprovantes > 0) ...[
                    const SizedBox(width: 10),
                    Icon(
                      Icons.attach_file_rounded,
                      size: 16,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    Text(' ${item.totalComprovantes}'),
                  ],
                  const Spacer(),
                  IconButton(
                    mouseCursor: SystemMouseCursors.click,
                    tooltip: 'Editar',
                    onPressed: onEditar,
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: AppTheme.seedColor,
                    ),
                  ),
                  IconButton(
                    mouseCursor: SystemMouseCursors.click,
                    tooltip: 'Excluir',
                    onPressed: onExcluir,
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: Colors.red,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
