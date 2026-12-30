import 'dart:typed_data';

import 'package:signals_flutter/signals_flutter.dart';

import 'instituicao_controller.dart';
import '../core/errors/app_exception.dart';
import '../core/utils/date_utils_br.dart';
import '../models/relatorio_dados.dart';
import '../models/relatorio_filtro.dart';
import '../models/tipo_periodo.dart';
import '../repositories/lancamento_repository.dart';
import '../services/relatorio_pdf_service.dart';

class RelatorioController {
  RelatorioController(
    this._lancamentoRepository,
    this._pdfService,
    this._instituicaoController,
  );

  final LancamentoRepository _lancamentoRepository;
  final RelatorioPdfService _pdfService;
  final InstituicaoController _instituicaoController;

  final filtro = signal<RelatorioFiltro>(
    RelatorioFiltro(
      tipoPeriodo: TipoPeriodo.mesAno,
      ano: DateTime.now().year,
      mes: DateTime.now().month,
      dataInicioCustom:
          DateUtilsBr.startOfMonth(DateTime.now().year, DateTime.now().month),
      dataFimCustom:
          DateUtilsBr.endOfMonth(DateTime.now().year, DateTime.now().month),
      incluirComprovantes: false,
    ),
  );

  final dadosPrevia = signal<RelatorioDados?>(null);
  final pdfBytes = signal<Uint8List?>(null);
  final nomeArquivo = signal<String?>(null);
  final carregando = signal<bool>(false);
  final erro = signal<String?>(null);

  void atualizarFiltro(RelatorioFiltro novoFiltro) {
    filtro.value = novoFiltro;
    erro.value = null;
  }

  /// Carrega a prévia tabular/KPI para os filtros selecionados.
  Future<void> atualizarPrevia() async {
    carregando.value = true;
    erro.value = null;
    try {
      final dados =
          await _lancamentoRepository.montarDadosRelatorio(filtro.value);
      dadosPrevia.value = dados;
      pdfBytes.value = null;
      nomeArquivo.value = null;
      if (dados.isVazio) {
        erro.value =
            'Nenhuma movimentação encontrada para os filtros selecionados. '
            'A geração de PDF permanece bloqueada até haver registros no período.';
      }
    } catch (e) {
      dadosPrevia.value = null;
      pdfBytes.value = null;
      erro.value = e.toString();
    } finally {
      carregando.value = false;
    }
  }

  /// Gera os bytes do PDF validando previamente que o relatório não está vazio.
  Future<bool> gerarPdf() async {
    carregando.value = true;
    erro.value = null;
    try {
      final dados =
          await _lancamentoRepository.montarDadosRelatorio(filtro.value);
      dadosPrevia.value = dados;

      if (dados.isVazio) {
        throw const EmptyReportException(
          'Não há movimentações financeiras para o setor, fonte e período selecionados. '
          'Não é permitido gerar relatório vazio.',
        );
      }

      final instituicao = _instituicaoController.config.value;
      if (instituicao == null || !instituicao.completa) {
        erro.value =
            'Dados institucionais incompletos: cadastre órgão, unidade, '
            'município/UF e CNPJ em Configurações antes de gerar o relatório.';
        return false;
      }

      final bytes = await _pdfService.gerarPdf(dados);
      pdfBytes.value = bytes;
      nomeArquivo.value = _pdfService.gerarNomeArquivo(dados);
      return true;
    } catch (e) {
      pdfBytes.value = null;
      nomeArquivo.value = null;
      erro.value = e.toString();
      return false;
    } finally {
      carregando.value = false;
    }
  }
}

