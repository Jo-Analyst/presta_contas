import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/fontes_controller.dart';
import '../controllers/lancamentos_controller.dart';
import '../controllers/setores_controller.dart';
import '../core/di/service_locator.dart';
import '../core/utils/brl_currency_input_formatter.dart';
import '../core/utils/currency_utils_br.dart';
import '../core/utils/date_utils_br.dart';
import '../models/comprovante.dart';
import '../models/lancamento.dart';
import '../models/tipo_movimento.dart';
import '../widgets/date_field_br.dart';

class LancamentoFormDialog extends StatefulWidget {
  const LancamentoFormDialog({super.key, this.lancamento});

  final Lancamento? lancamento;

  @override
  State<LancamentoFormDialog> createState() => _LancamentoFormDialogState();
}

class _LancamentoFormDialogState extends State<LancamentoFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final LancamentosController _lancCtrl;
  late final SetoresController _setoresCtrl;
  late final FontesController _fontesCtrl;

  int? _setorId;
  int? _fonteId;
  late TipoMovimento _tipo;
  late DateTime _dataMovimento;
  int? _lancamentoIdAtual;

  late final TextEditingController _valorCtrl;
  late final TextEditingController _descricaoCtrl;
  late final TextEditingController _documentoCtrl;
  late final TextEditingController _favorecidoCtrl;
  late final TextEditingController _categoriaCtrl;
  late final TextEditingController _observacaoCtrl;
  late final FocusNode _valorFocus;

  List<Comprovante> _comprovantes = [];
  bool _salvando = false;
  String? _erroLocal;
  int? _saldoFonteCentavos;
  bool _saldoFonteCarregando = false;

  @override
  void initState() {
    super.initState();
    _lancCtrl = getIt<LancamentosController>();
    _setoresCtrl = getIt<SetoresController>();
    _fontesCtrl = getIt<FontesController>();

    final l = widget.lancamento;
    final setoresAtivos = _setoresCtrl.ativos.value;
    final fontesAtivas = _fontesCtrl.ativas.value;

    _lancamentoIdAtual = l?.id;
    _setorId =
        l?.setorId ??
        _lancCtrl.filtroSetorId.value ??
        (setoresAtivos.isNotEmpty ? setoresAtivos.first.id : null);
    _fonteId =
        l?.fonteId ??
        _lancCtrl.filtroFonteId.value ??
        (fontesAtivas.isNotEmpty ? fontesAtivas.first.id : null);
    _tipo = l?.tipo ?? TipoMovimento.saida;
    _dataMovimento = l?.dataMovimento ?? DateUtilsBr.dateOnly(DateTime.now());

    _valorCtrl = TextEditingController(
      text: l == null
          ? '0,00'
          : CurrencyUtilsBr.formatCentavosSemSimbolo(l.valorCentavos),
    );
    _descricaoCtrl = TextEditingController(text: l?.descricao ?? '');
    _documentoCtrl = TextEditingController(text: l?.numeroDocumento ?? '');
    _favorecidoCtrl = TextEditingController(text: l?.favorecido ?? '');
    _categoriaCtrl = TextEditingController(text: l?.categoria ?? '');
    _observacaoCtrl = TextEditingController(text: l?.observacao ?? '');

    _valorFocus = FocusNode()..addListener(_aoFocarValor);

    if (_lancamentoIdAtual != null) {
      _carregarComprovantes();
    }

    _valorCtrl.addListener(_aoMudarValor);
    _atualizarSaldoFonte();
  }

  void _aoMudarValor() {
    if (mounted) setState(() {});
  }

  Future<void> _atualizarSaldoFonte() async {
    final fonteId = _fonteId;
    final setorId = _setorId;
    if (fonteId == null || setorId == null) {
      if (mounted) {
        setState(() {
          _saldoFonteCentavos = null;
          _saldoFonteCarregando = false;
        });
      }
      return;
    }
    if (mounted) setState(() => _saldoFonteCarregando = true);
    int? saldo;
    try {
      saldo = await _lancCtrl.saldoDisponivelFonte(
        fonteId,
        setorId: setorId,
        ignorarLancamentoId: _lancamentoIdAtual,
      );
    } catch (_) {
      saldo = null;
    }
    if (!mounted) return;
    setState(() {
      _saldoFonteCentavos = saldo;
      _saldoFonteCarregando = false;
    });
  }

  /// Erro de saldo para SAÍDA: fonte sem saldo ou valor acima do disponível.
  String? get _erroSaldo {
    if (_tipo != TipoMovimento.saida) return null;
    final saldo = _saldoFonteCentavos;
    if (saldo == null) return null;
    if (saldo <= 0) {
      return 'Esta fonte não possui saldo disponível para saídas.';
    }
    final valor = CurrencyUtilsBr.parseCentavos(_valorCtrl.text) ?? 0;
    if (valor > saldo) {
      return 'Saldo insuficiente. Disponível: '
          '${CurrencyUtilsBr.formatCentavos(saldo)}.';
    }
    return null;
  }

  bool get _bloqueadoPorSaldo => _erroSaldo != null;

  void _aoFocarValor() {
    if (!_valorFocus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_valorFocus.hasFocus) return;
      final texto = _valorCtrl.text;
      _valorCtrl.selection = TextSelection.collapsed(offset: texto.length);
    });
  }

  @override
  void dispose() {
    _valorFocus.dispose();
    _valorCtrl.dispose();
    _descricaoCtrl.dispose();
    _documentoCtrl.dispose();
    _favorecidoCtrl.dispose();
    _categoriaCtrl.dispose();
    _observacaoCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregarComprovantes() async {
    final id = _lancamentoIdAtual;
    if (id == null) return;
    final itens = await _lancCtrl.listarComprovantes(id);
    if (mounted) {
      setState(() => _comprovantes = itens);
    }
  }

  Future<void> _salvar({bool fecharAposSalvar = true}) async {
    if (!_formKey.currentState!.validate()) return;
    if (_setorId == null) {
      setState(() => _erroLocal = 'Selecione o setor obrigatório.');
      return;
    }
    if (_fonteId == null) {
      setState(() => _erroLocal = 'Selecione a fonte de recurso.');
      return;
    }

    final centavos = CurrencyUtilsBr.parseCentavos(_valorCtrl.text);
    if (centavos == null || centavos <= 0) {
      setState(() => _erroLocal = 'Informe um valor válido maior que zero.');
      return;
    }

    setState(() {
      _salvando = true;
      _erroLocal = null;
    });

    final novo = Lancamento(
      id: _lancamentoIdAtual,
      setorId: _setorId!,
      fonteId: _fonteId!,
      dataMovimentoIso: DateUtilsBr.toIso(_dataMovimento),
      tipo: _tipo,
      valorCentavos: centavos,
      descricao: _descricaoCtrl.text.trim(),
      numeroDocumento: _documentoCtrl.text.trim(),
      favorecido: _favorecidoCtrl.text.trim(),
      categoria: _categoriaCtrl.text.trim(),
      observacao: _observacaoCtrl.text.trim(),
      criadoEm: widget.lancamento?.criadoEm,
    );

    final savedId = await _lancCtrl.salvar(novo);
    if (!mounted) return;

    setState(() => _salvando = false);

    if (savedId == null) {
      setState(() => _erroLocal = _lancCtrl.erro.value ?? 'Erro ao salvar.');
      return;
    }

    _lancamentoIdAtual = savedId;
    if (fecharAposSalvar) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _anexarComprovante() async {
    if (_lancamentoIdAtual == null) {
      await _salvar(fecharAposSalvar: false);
      if (_lancamentoIdAtual == null) return;
    }

    final anexados = await _lancCtrl.anexarComprovantes(_lancamentoIdAtual!);
    if (!mounted) return;
    if (anexados == 0 && _lancCtrl.erro.value != null) {
      setState(() => _erroLocal = _lancCtrl.erro.value);
      return;
    }
    await _carregarComprovantes();
    if (anexados > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            anexados == 1
                ? '1 comprovante anexado.'
                : '$anexados comprovantes anexados.',
          ),
        ),
      );
    }
  }

  Future<void> _removerComprovante(Comprovante comp) async {
    final erro = await _lancCtrl.removerComprovante(comp);
    if (!mounted) return;
    if (erro != null) {
      setState(() => _erroLocal = erro);
      return;
    }
    await _carregarComprovantes();
  }

  Widget _buildSaldoFonte(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final erroSaldo = _erroSaldo;

    if (_saldoFonteCarregando) {
      return Row(
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
          Text(
            'Calculando saldo da fonte...',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );
    }

    final saldo = _saldoFonteCentavos;
    if (saldo == null) return const SizedBox.shrink();

    final temErro = erroSaldo != null;
    final corFundo = temErro ? scheme.errorContainer : scheme.primaryContainer;
    final corTexto =
        temErro ? scheme.onErrorContainer : scheme.onPrimaryContainer;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: corFundo,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Saldo disponível (setor + fonte): '
            '${CurrencyUtilsBr.formatCentavos(saldo)}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: corTexto,
                  fontWeight: FontWeight.w700,
                ),
          ),
          if (temErro) ...[
            const SizedBox(height: 4),
            Text(
              erroSaldo,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final setores = _setoresCtrl.setores.value;
    final fontes = _fontesCtrl.fontes.value;
    final isEdit = _lancamentoIdAtual != null;

    return AlertDialog(
      title: Text(isEdit ? 'Editar Lançamento' : 'Novo Lançamento'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_erroLocal != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _erroLocal!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SegmentedButton<TipoMovimento>(
                  segments: const [
                    ButtonSegment(
                      value: TipoMovimento.entrada,
                      label: Text('Entrada'),
                      icon: Icon(Icons.arrow_downward_rounded),
                    ),
                    ButtonSegment(
                      value: TipoMovimento.saida,
                      label: Text('Saída'),
                      icon: Icon(Icons.arrow_upward_rounded),
                    ),
                  ],
                  selected: {_tipo},
                  onSelectionChanged: (s) => setState(() => _tipo = s.first),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _setorId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Setor (obrigatório) *',
                  ),
                  items: setores
                      .map(
                        (s) => DropdownMenuItem(
                          value: s.id,
                          child: Text(
                            s.ativo
                                ? s.rotuloExibicao
                                : '${s.rotuloExibicao} (inativo)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() => _setorId = v);
                    _atualizarSaldoFonte();
                  },
                  validator: (v) => v == null ? 'Selecione um setor.' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _fonteId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Fonte de Recurso *',
                  ),
                  items: fontes
                      .map(
                        (f) => DropdownMenuItem(
                          value: f.id,
                          child: Text(
                            f.ativo
                                ? f.rotuloExibicao
                                : '${f.rotuloExibicao} (inativa)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() => _fonteId = v);
                    _atualizarSaldoFonte();
                  },
                  validator: (v) => v == null ? 'Selecione uma fonte.' : null,
                ),
                if (_tipo == TipoMovimento.saida) ...[
                  const SizedBox(height: 8),
                  _buildSaldoFonte(context),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DateFieldBr(
                        label: 'Data (dd/MM/yyyy) *',
                        value: _dataMovimento,
                        onChanged: (d) => setState(() => _dataMovimento = d),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _valorCtrl,
                        focusNode: _valorFocus,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.end,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          const BrlCurrencyInputFormatter(maxDigits: 14),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Valor (R\$) *',
                          hintText: '0,00',
                        ),
                        validator: (v) {
                          final c = CurrencyUtilsBr.parseCentavos(v ?? '');
                          if (c == null || c <= 0) return 'Valor inválido';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descricaoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Descrição / Histórico *',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Informe a descrição.'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _documentoCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nº Documento / NF',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _categoriaCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Categoria',
                          hintText: 'Ex.: Material, Oficina',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _favorecidoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Favorecido / Fornecedor',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _observacaoCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Observações'),
                ),
                const SizedBox(height: 16),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Comprovantes (${_comprovantes.length})',
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    TextButton.icon(
                      onPressed: _salvando ? null : _anexarComprovante,
                      icon: const Icon(Icons.attach_file_rounded, size: 18),
                      label: const Text('Anexar imagens/PDF'),
                    ),
                  ],
                ),
                if (_comprovantes.isEmpty)
                  Text(
                    'Nenhum comprovante anexado. Formatos: PNG, JPG, WEBP ou PDF '
                    '(até 15 MB cada; é possível selecionar vários arquivos).',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  ..._comprovantes.map(
                    (c) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        c.tipoArquivo == TipoArquivoComprovante.pdf
                            ? Icons.picture_as_pdf_rounded
                            : Icons.image_outlined,
                      ),
                      title: Text(
                        c.nomeOriginal,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${c.tipoArquivo.label} • ${c.tamanhoFormatado}',
                      ),
                      trailing: IconButton(
                        tooltip: 'Remover comprovante',
                        onPressed: () => _removerComprovante(c),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.red,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: (_salvando || _bloqueadoPorSaldo)
              ? null
              : () => _salvar(fecharAposSalvar: true),
          icon: _salvando
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_rounded, size: 18),
          label: const Text('Salvar'),
        ),
      ],
    );
  }
}
