import 'dart:io';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/config/app_config.dart';
import '../core/errors/app_exception.dart';
import '../core/utils/currency_utils_br.dart';
import '../core/utils/date_utils_br.dart';
import '../models/comprovante.dart';
import '../models/lancamento.dart';
import '../models/relatorio_dados.dart';
import '../models/tipo_movimento.dart';

/// Serviço de geração de relatórios PDF de prestação de contas (`pdf` + `printing`).
///
/// Características:
/// - Suporta relatório de **um setor específico** (com assinatura do responsável)
///   ou **consolidado geral** agrupado por setor com subtotais e total geral.
/// - Exibe saldo anterior (`data_movimento < inicio`), entradas, saídas e saldo final.
/// - Bloqueia geração vazia com [EmptyReportException].
/// - Suporta anexo opcional de comprovantes (imagens e páginas de PDF rasterizadas).
/// - Usa fontes Helvetica embutidas para funcionar 100% offline no Android e Windows.
class RelatorioPdfService {
  RelatorioPdfService(this._config);

  final AppConfig _config;

  static const PdfColor _corPrimaria = PdfColor.fromInt(0xFF0F4C5C);
  static const PdfColor _corSecundaria = PdfColor.fromInt(0xFFEDF4F6);
  static const PdfColor _corEntrada = PdfColor.fromInt(0xFF1B7F5A);
  static const PdfColor _corSaida = PdfColor.fromInt(0xFFB33A3A);
  static const PdfColor _corBorda = PdfColor.fromInt(0xFFCBD5E1);
  static const PdfColor _corTextoMuted = PdfColor.fromInt(0xFF475569);

  /// Gera nome de arquivo seguro usando `dd-MM-yyyy` (nunca `/`).
  String gerarNomeArquivo(RelatorioDados dados) {
    final escopo = dados.filtro.isConsolidado
        ? 'consolidado_geral'
        : DateUtilsBr.sanitizeFileSegment(
            dados.setorSelecionado?.sigla ?? 'setor_${dados.filtro.setorId}',
          );
    final fonte = dados.fonteSelecionada == null
        ? 'todas_fontes'
        : DateUtilsBr.sanitizeFileSegment(dados.fonteSelecionada!.codigo);
    return 'prestacao_contas_${escopo}_${fonte}_${dados.filtro.sufixoPeriodoArquivo}.pdf';
  }

  /// Gera os bytes do PDF pronto para pré-visualização, impressão ou salvamento.
  Future<Uint8List> gerarPdf(RelatorioDados dados) async {
    if (dados.isVazio) {
      throw const EmptyReportException(
        'Não há movimentações financeiras para o setor, fonte e período selecionados. '
        'O relatório não pode ser gerado vazio.',
      );
    }

    final fontRegular = pw.Font.helvetica();
    final fontBold = pw.Font.helveticaBold();

    final doc = pw.Document(
      title:
          'Prestação de Contas - Promoção Social - ${dados.filtro.rotuloPeriodoBr}',
      author: _config.orgaoNome,
      subject: dados.filtro.isConsolidado
          ? 'Relatório Consolidado por Setor'
          : 'Relatório Setorial - ${dados.setorSelecionado?.rotuloExibicao ?? ""}',
    );

    final theme = pw.ThemeData.withFont(base: fontRegular, bold: fontBold);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 30, 28, 32),
        theme: theme,
        header: (context) => _buildHeader(context, dados),
        footer: (context) => _buildFooter(context, dados),
        build: (context) => [
          _buildMetadados(dados),
          pw.SizedBox(height: 12),
          _buildQuadroResumo(
            titulo: dados.filtro.isConsolidado
                ? 'RESUMO FINANCEIRO CONSOLIDADO DO PERÍODO'
                : 'RESUMO FINANCEIRO DO SETOR NO PERÍODO',
            resumo: dados.resumoGeral,
          ),
          pw.SizedBox(height: 14),
          ...dados.grupos.map(_buildSecaoSetor),
          if (dados.filtro.isConsolidado && dados.grupos.length > 1) ...[
            pw.SizedBox(height: 8),
            _buildResumoConsolidadoPorSetor(dados),
          ],
          pw.SizedBox(height: 22),
          _buildAssinaturas(dados),
        ],
      ),
    );

    if (dados.filtro.incluirComprovantes && dados.totalComprovantes > 0) {
      await _adicionarPaginasComprovantes(doc, theme, dados);
    }

    return doc.save();
  }

  pw.Widget _buildHeader(pw.Context context, RelatorioDados dados) {
    final escopo = dados.filtro.isConsolidado
        ? 'CONSOLIDADO GERAL POR SETOR'
        : 'SETOR: ${dados.setorSelecionado?.rotuloExibicao.toUpperCase() ?? ""}';

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _corPrimaria, width: 1.5),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  _config.orgaoNome.toUpperCase(),
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    color: _corTextoMuted,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  _config.unidadeNome,
                  style: pw.TextStyle(
                    fontSize: 12,
                    color: _corPrimaria,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'PRESTAÇÃO DE CONTAS - $escopo',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                _config.municipioUf,
                style: const pw.TextStyle(fontSize: 8, color: _corTextoMuted),
              ),
              pw.Text(
                'CNPJ: ${_config.cnpjOrgao}',
                style: const pw.TextStyle(fontSize: 8, color: _corTextoMuted),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Emissão: ${DateUtilsBr.toBrDateTimeComSegundos(dados.geradoEm)}',
                style: const pw.TextStyle(fontSize: 7.5, color: _corTextoMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFooter(pw.Context context, RelatorioDados dados) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _corBorda, width: 0.6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Período: ${dados.filtro.rotuloPeriodoBr}',
            style: const pw.TextStyle(fontSize: 7.5, color: _corTextoMuted),
          ),
          pw.Text(
            'Página ${context.pageNumber} de ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 7.5, color: _corTextoMuted),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildMetadados(RelatorioDados dados) {
    final fonteLabel = dados.fonteSelecionada == null
        ? 'Todas as fontes de recurso'
        : dados.fonteSelecionada!.rotuloExibicao;
    final setorLabel = dados.setorSelecionado == null
        ? 'Todos os setores (agrupado com subtotais)'
        : dados.setorSelecionado!.rotuloExibicao;

    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: _corSecundaria,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _corBorda, width: 0.5),
      ),
      child: pw.Wrap(
        spacing: 18,
        runSpacing: 4,
        children: [
          _metaItem('Período', dados.filtro.rotuloPeriodoBr),
          _metaItem('Escopo', setorLabel),
          _metaItem('Fonte de Recurso', fonteLabel),
          _metaItem('Lançamentos', '${dados.totalLancamentos}'),
          if (dados.filtro.incluirComprovantes)
            _metaItem('Comprovantes Anexados', '${dados.totalComprovantes}'),
        ],
      ),
    );
  }

  pw.Widget _metaItem(String label, String value) {
    return pw.RichText(
      text: pw.TextSpan(
        style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.black),
        children: [
          pw.TextSpan(
            text: '$label: ',
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: _corPrimaria,
            ),
          ),
          pw.TextSpan(text: value),
        ],
      ),
    );
  }

  pw.Widget _buildQuadroResumo({
    required String titulo,
    required ResumoSaldo resumo,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          titulo,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
            color: _corPrimaria,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Row(
          children: [
            _kpiBox(
              'Saldo Anterior',
              CurrencyUtilsBr.formatCentavos(resumo.saldoAnteriorCentavos),
              PdfColors.black,
            ),
            pw.SizedBox(width: 6),
            _kpiBox(
              'Entradas',
              CurrencyUtilsBr.formatCentavos(resumo.totalEntradasCentavos),
              _corEntrada,
            ),
            pw.SizedBox(width: 6),
            _kpiBox(
              'Saídas',
              CurrencyUtilsBr.formatCentavos(resumo.totalSaidasCentavos),
              _corSaida,
            ),
            pw.SizedBox(width: 6),
            _kpiBox(
              'Saldo Final',
              CurrencyUtilsBr.formatCentavos(resumo.saldoFinalCentavos),
              resumo.saldoFinalCentavos < 0 ? _corSaida : _corPrimaria,
              destaque: true,
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _kpiBox(
    String label,
    String valor,
    PdfColor color, {
    bool destaque = false,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: pw.BoxDecoration(
          color: destaque ? _corSecundaria : PdfColors.white,
          borderRadius: pw.BorderRadius.circular(4),
          border: pw.Border.all(
            color: destaque ? _corPrimaria : _corBorda,
            width: destaque ? 0.9 : 0.6,
          ),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 7.5, color: _corTextoMuted),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              valor,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _buildSecaoSetor(GrupoSetorRelatorio grupo) {
    var saldoCorrente = grupo.resumo.saldoAnteriorCentavos;
    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _corPrimaria),
        children: [
          _th('Data'),
          _th('Doc.'),
          _th('Descrição / Favorecido'),
          _th('Fonte'),
          _th('Entrada', align: pw.TextAlign.right),
          _th('Saída', align: pw.TextAlign.right),
          _th('Saldo', align: pw.TextAlign.right),
        ],
      ),
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _corSecundaria),
        children: [
          _td('-', bold: true),
          _td('-'),
          _td('Saldo anterior ao período', bold: true),
          _td('-'),
          _td('-', align: pw.TextAlign.right),
          _td('-', align: pw.TextAlign.right),
          _td(
            CurrencyUtilsBr.formatCentavosSemSimbolo(saldoCorrente),
            align: pw.TextAlign.right,
            bold: true,
          ),
        ],
      ),
    ];

    for (var i = 0; i < grupo.lancamentos.length; i++) {
      final item = grupo.lancamentos[i];
      saldoCorrente += item.valorComSinalCentavos;

      final descComDetalhes = _formatarDescricaoTabela(item);
      final bg = i.isEven
          ? PdfColors.white
          : const PdfColor.fromInt(0xFFF8FAFC);

      rows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(color: bg),
          children: [
            _td(item.dataMovimentoBr),
            _td(item.numeroDocumento ?? '-'),
            _td(descComDetalhes),
            _td(item.fonteCodigo ?? '-'),
            _td(
              item.tipo == TipoMovimento.entrada
                  ? CurrencyUtilsBr.formatCentavosSemSimbolo(item.valorCentavos)
                  : '-',
              align: pw.TextAlign.right,
              color: item.tipo == TipoMovimento.entrada ? _corEntrada : null,
            ),
            _td(
              item.tipo == TipoMovimento.saida
                  ? CurrencyUtilsBr.formatCentavosSemSimbolo(item.valorCentavos)
                  : '-',
              align: pw.TextAlign.right,
              color: item.tipo == TipoMovimento.saida ? _corSaida : null,
            ),
            _td(
              CurrencyUtilsBr.formatCentavosSemSimbolo(saldoCorrente),
              align: pw.TextAlign.right,
              color: saldoCorrente < 0 ? _corSaida : null,
            ),
          ],
        ),
      );
    }

    // Linha de subtotal do setor
    rows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _corSecundaria),
        children: [
          _td('SUBTOTAL', bold: true),
          _td('${grupo.lancamentos.length} reg.', bold: true),
          _td('Totais do setor ${grupo.setor.sigla}', bold: true),
          _td(''),
          _td(
            CurrencyUtilsBr.formatCentavosSemSimbolo(
              grupo.resumo.totalEntradasCentavos,
            ),
            align: pw.TextAlign.right,
            bold: true,
            color: _corEntrada,
          ),
          _td(
            CurrencyUtilsBr.formatCentavosSemSimbolo(
              grupo.resumo.totalSaidasCentavos,
            ),
            align: pw.TextAlign.right,
            bold: true,
            color: _corSaida,
          ),
          _td(
            CurrencyUtilsBr.formatCentavosSemSimbolo(
              grupo.resumo.saldoFinalCentavos,
            ),
            align: pw.TextAlign.right,
            bold: true,
            color: grupo.resumo.saldoFinalCentavos < 0
                ? _corSaida
                : _corPrimaria,
          ),
        ],
      ),
    );

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: const pw.BoxDecoration(
              color: _corSecundaria,
              border: pw.Border(
                left: pw.BorderSide(color: _corPrimaria, width: 3),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  grupo.setor.rotuloExibicao,
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _corPrimaria,
                  ),
                ),
                pw.Text(
                  'Responsável: ${grupo.setor.responsavelNome}',
                  style: const pw.TextStyle(
                    fontSize: 7.5,
                    color: _corTextoMuted,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Table(
            border: pw.TableBorder.all(color: _corBorda, width: 0.4),
            columnWidths: const {
              0: pw.FixedColumnWidth(54),
              1: pw.FixedColumnWidth(46),
              2: pw.FlexColumnWidth(3.2),
              3: pw.FixedColumnWidth(52),
              4: pw.FixedColumnWidth(58),
              5: pw.FixedColumnWidth(58),
              6: pw.FixedColumnWidth(62),
            },
            children: rows,
          ),
        ],
      ),
    );
  }

  pw.Widget _buildResumoConsolidadoPorSetor(RelatorioDados dados) {
    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _corPrimaria),
        children: [
          _th('Setor'),
          _th('Saldo Anterior', align: pw.TextAlign.right),
          _th('Entradas', align: pw.TextAlign.right),
          _th('Saídas', align: pw.TextAlign.right),
          _th('Saldo Final', align: pw.TextAlign.right),
        ],
      ),
      ...dados.grupos.map(
        (g) => pw.TableRow(
          children: [
            _td(g.setor.rotuloExibicao),
            _td(
              CurrencyUtilsBr.formatCentavos(g.resumo.saldoAnteriorCentavos),
              align: pw.TextAlign.right,
            ),
            _td(
              CurrencyUtilsBr.formatCentavos(g.resumo.totalEntradasCentavos),
              align: pw.TextAlign.right,
              color: _corEntrada,
            ),
            _td(
              CurrencyUtilsBr.formatCentavos(g.resumo.totalSaidasCentavos),
              align: pw.TextAlign.right,
              color: _corSaida,
            ),
            _td(
              CurrencyUtilsBr.formatCentavos(g.resumo.saldoFinalCentavos),
              align: pw.TextAlign.right,
              bold: true,
            ),
          ],
        ),
      ),
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _corSecundaria),
        children: [
          _td('TOTAL GERAL CONSOLIDADO', bold: true),
          _td(
            CurrencyUtilsBr.formatCentavos(
              dados.resumoGeral.saldoAnteriorCentavos,
            ),
            align: pw.TextAlign.right,
            bold: true,
          ),
          _td(
            CurrencyUtilsBr.formatCentavos(
              dados.resumoGeral.totalEntradasCentavos,
            ),
            align: pw.TextAlign.right,
            bold: true,
            color: _corEntrada,
          ),
          _td(
            CurrencyUtilsBr.formatCentavos(
              dados.resumoGeral.totalSaidasCentavos,
            ),
            align: pw.TextAlign.right,
            bold: true,
            color: _corSaida,
          ),
          _td(
            CurrencyUtilsBr.formatCentavos(
              dados.resumoGeral.saldoFinalCentavos,
            ),
            align: pw.TextAlign.right,
            bold: true,
            color: _corPrimaria,
          ),
        ],
      ),
    ];

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'QUADRO CONSOLIDADO POR SETOR (SUBTOTAIS E TOTAL GERAL)',
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
            color: _corPrimaria,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Table(
          border: pw.TableBorder.all(color: _corBorda, width: 0.4),
          columnWidths: const {
            0: pw.FlexColumnWidth(2.6),
            1: pw.FlexColumnWidth(1.1),
            2: pw.FlexColumnWidth(1.1),
            3: pw.FlexColumnWidth(1.1),
            4: pw.FlexColumnWidth(1.1),
          },
          children: rows,
        ),
      ],
    );
  }

  pw.Widget _buildAssinaturas(RelatorioDados dados) {
    final localData =
        '${_config.municipioUf}, ${DateUtilsBr.toBr(dados.geradoEm)}.';

    final blocos = <pw.Widget>[];
    if (!dados.filtro.isConsolidado && dados.setorSelecionado != null) {
      final setor = dados.setorSelecionado!;
      final subtitulo = [
        setor.responsavelCargo,
        if (setor.responsavelMatricula != null &&
            setor.responsavelMatricula!.isNotEmpty)
          'Matrícula: ${setor.responsavelMatricula}',
      ].join(' - ');
      blocos.add(
        _linhaAssinatura(nome: setor.responsavelNome, cargo: subtitulo),
      );
    }

    // blocos.add(
    //   _linhaAssinatura(
    //     nome: _config.coordenadorPadrao.isEmpty
    //         ? 'Coordenação Promoção Social'
    //         : _config.coordenadorPadrao,
    //     cargo: [
    //       _config.coordenadorCargo,
    //       if (_config.coordenadorMatricula.isNotEmpty)
    //         'Matrícula: ${_config.coordenadorMatricula}',
    //     ].join(' - '),
    //   ),
    // );

    if (dados.filtro.isConsolidado) {
      blocos.add(
        _linhaAssinatura(
          nome: 'Conferência / Controle Interno',
          cargo: 'Responsável pela Análise Contábil',
        ),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Declaro que os lançamentos e saldos acima conferem com os registros internos e documentação comprobatória arquivada.',
          style: const pw.TextStyle(fontSize: 8, color: _corTextoMuted),
        ),
        pw.SizedBox(height: 4),
        pw.Text(localData, style: const pw.TextStyle(fontSize: 8.5)),
        pw.SizedBox(height: 26),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < blocos.length; i++) ...[
              if (i > 0) pw.SizedBox(width: 28),
              pw.Expanded(child: blocos[i]),
            ],
          ],
        ),
      ],
    );
  }

  pw.Widget _linhaAssinatura({required String nome, required String cargo}) {
    return pw.Column(
      children: [
        pw.Container(
          width: double.infinity,
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: PdfColors.black, width: 0.7),
            ),
          ),
          padding: const pw.EdgeInsets.only(top: 4),
          child: pw.Column(
            children: [
              pw.Text(
                nome,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                cargo,
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 7.5, color: _corTextoMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _adicionarPaginasComprovantes(
    pw.Document doc,
    pw.ThemeData theme,
    RelatorioDados dados,
  ) async {
    for (final grupo in dados.grupos) {
      for (final lanc in grupo.lancamentos) {
        final anexos = dados.comprovantesPorLancamento[lanc.id] ?? const [];
        for (final comp in anexos) {
          final file = File(comp.caminhoArquivo);
          if (!await file.exists()) {
            doc.addPage(
              pw.Page(
                pageFormat: PdfPageFormat.a4,
                margin: const pw.EdgeInsets.all(28),
                theme: theme,
                build: (_) => pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _buildComprovanteHeader(lanc, comp),
                    pw.SizedBox(height: 16),
                    pw.Container(
                      width: double.infinity,
                      padding: const pw.EdgeInsets.all(14),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: _corSaida, width: 1),
                      ),
                      child: pw.Text(
                        'Arquivo físico não encontrado no dispositivo: ${comp.nomeOriginal}',
                        style: const pw.TextStyle(
                          color: _corSaida,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
            continue;
          }

          final bytes = await file.readAsBytes();
          if (comp.tipoArquivo == TipoArquivoComprovante.imagem) {
            final img = pw.MemoryImage(bytes);
            doc.addPage(
              pw.Page(
                pageFormat: PdfPageFormat.a4,
                margin: const pw.EdgeInsets.all(28),
                theme: theme,
                build: (_) => pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _buildComprovanteHeader(lanc, comp),
                    pw.SizedBox(height: 10),
                    pw.Expanded(
                      child: pw.Center(
                        child: pw.Image(img, fit: pw.BoxFit.contain),
                      ),
                    ),
                  ],
                ),
              ),
            );
          } else {
            // Rasteriza páginas do PDF anexo via `printing` (funciona em Android e Windows).
            try {
              var pageNum = 0;
              await for (final rasterPage in Printing.raster(bytes, dpi: 125)) {
                pageNum++;
                final pngBytes = await rasterPage.toPng();
                final img = pw.MemoryImage(pngBytes);
                doc.addPage(
                  pw.Page(
                    pageFormat: PdfPageFormat.a4,
                    margin: const pw.EdgeInsets.all(28),
                    theme: theme,
                    build: (_) => pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _buildComprovanteHeader(
                          lanc,
                          comp,
                          paginaAnexo: pageNum,
                        ),
                        pw.SizedBox(height: 10),
                        pw.Expanded(
                          child: pw.Center(
                            child: pw.Image(img, fit: pw.BoxFit.contain),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
            } catch (_) {
              doc.addPage(
                pw.Page(
                  pageFormat: PdfPageFormat.a4,
                  margin: const pw.EdgeInsets.all(28),
                  theme: theme,
                  build: (_) => pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _buildComprovanteHeader(lanc, comp),
                      pw.SizedBox(height: 16),
                      pw.Text(
                        'Não foi possível renderizar automaticamente o PDF anexo "${comp.nomeOriginal}". '
                        'Verifique o arquivo original arquivado.',
                        style: const pw.TextStyle(
                          color: _corSaida,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
          }
        }
      }
    }
  }

  pw.Widget _buildComprovanteHeader(
    Lancamento lanc,
    Comprovante comp, {
    int? paginaAnexo,
  }) {
    final hashPrefix = comp.sha256.length >= 16
        ? comp.sha256.substring(0, 16)
        : comp.sha256;
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: _corSecundaria,
        border: pw.Border.all(color: _corPrimaria, width: 0.7),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'ANEXO COMPROBATÓRIO - LANÇAMENTO #${lanc.id ?? "-"}${paginaAnexo != null ? " (Pág. $paginaAnexo)" : ""}',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _corPrimaria,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Data: ${lanc.dataMovimentoBr} | Setor: ${lanc.setorSigla ?? ""} | '
            '${lanc.tipo.label}: ${CurrencyUtilsBr.formatCentavos(lanc.valorCentavos)} | '
            'Descrição: ${lanc.descricao}',
            style: const pw.TextStyle(fontSize: 7.5),
          ),
          pw.Text(
            'Arquivo: ${comp.nomeOriginal} (${comp.tamanhoFormatado}) | SHA-256: $hashPrefix...',
            style: const pw.TextStyle(fontSize: 7, color: _corTextoMuted),
          ),
        ],
      ),
    );
  }

  String _formatarDescricaoTabela(Lancamento item) {
    final parts = <String>[item.descricao];
    if (item.favorecido != null && item.favorecido!.trim().isNotEmpty) {
      parts.add('Fav.: ${item.favorecido!.trim()}');
    }
    if (item.totalComprovantes > 0) {
      parts.add('[${item.totalComprovantes} anexo(s)]');
    }
    return parts.join(' - ');
  }

  pw.Widget _th(String text, {pw.TextAlign align = pw.TextAlign.left}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 7.5,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
      ),
    );
  }

  pw.Widget _td(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
    bool bold = false,
    PdfColor? color,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 7.2,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? PdfColors.black,
        ),
      ),
    );
  }
}
