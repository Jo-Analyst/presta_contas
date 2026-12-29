import 'package:signals_flutter/signals_flutter.dart';

import '../core/utils/date_utils_br.dart';
import '../models/comprovante.dart';
import '../models/lancamento.dart';
import '../models/relatorio_dados.dart';
import '../models/tipo_movimento.dart';
import '../repositories/comprovante_repository.dart';
import '../repositories/lancamento_repository.dart';
import '../services/arquivo_comprovante_service.dart';

class LancamentosController {
  LancamentosController(
    this._repository,
    this._comprovanteRepository,
    this._arquivoService,
  );

  final LancamentoRepository _repository;
  final ComprovanteRepository _comprovanteRepository;
  final ArquivoComprovanteService _arquivoService;

  final lancamentos = signal<List<Lancamento>>([]);
  final resumoPeriodo = signal<ResumoSaldo>(ResumoSaldo.zero);
  final resumoSetoresDashboard = signal<List<GrupoSetorRelatorio>>([]);

  final filtroSetorId = signal<int?>(null);
  final filtroFonteId = signal<int?>(null);
  final filtroTipo = signal<TipoMovimento?>(null);
  final filtroInicio = signal<DateTime>(
    DateUtilsBr.startOfMonth(DateTime.now().year, DateTime.now().month),
  );
  final filtroFim = signal<DateTime>(
    DateUtilsBr.endOfMonth(DateTime.now().year, DateTime.now().month),
  );
  final busca = signal<String>('');

  final carregando = signal<bool>(false);
  final erro = signal<String?>(null);

  Future<void> carregar() async {
    carregando.value = true;
    erro.value = null;
    try {
      final inicioIso = DateUtilsBr.toIso(filtroInicio.value);
      final fimIso = DateUtilsBr.toIso(filtroFim.value);

      final lista = await _repository.listar(
        setorId: filtroSetorId.value,
        fonteId: filtroFonteId.value,
        tipo: filtroTipo.value,
        dataInicioIso: inicioIso,
        dataFimIso: fimIso,
        busca: busca.value,
      );

      final resumo = await _repository.calcularResumoPeriodo(
        dataInicioIso: inicioIso,
        dataFimIso: fimIso,
        setorId: filtroSetorId.value,
        fonteId: filtroFonteId.value,
      );

      final gruposDash = await _repository.resumoPorSetor(
        dataInicioIso: inicioIso,
        dataFimIso: fimIso,
        fonteId: filtroFonteId.value,
      );

      lancamentos.value = lista;
      resumoPeriodo.value = resumo;
      resumoSetoresDashboard.value = gruposDash;
    } catch (e) {
      erro.value = e.toString();
    } finally {
      carregando.value = false;
    }
  }

  Future<void> aplicarPeriodoMesAtual() async {
    final now = DateTime.now();
    filtroInicio.value = DateUtilsBr.startOfMonth(now.year, now.month);
    filtroFim.value = DateUtilsBr.endOfMonth(now.year, now.month);
    await carregar();
  }

  Future<void> aplicarPeriodoAnoAtual() async {
    final year = DateTime.now().year;
    filtroInicio.value = DateUtilsBr.startOfYear(year);
    filtroFim.value = DateUtilsBr.endOfYear(year);
    await carregar();
  }

  Future<void> limparFiltros() async {
    filtroSetorId.value = null;
    filtroFonteId.value = null;
    filtroTipo.value = null;
    busca.value = '';
    await aplicarPeriodoMesAtual();
  }

  /// Saldo acumulado (centavos) de uma fonte de recurso, opcionalmente
  /// restrito a um setor (`setor_id + fonte_id`), ignorando opcionalmente
  /// um lançamento (edição). Lança exceção em erro de banco.
  Future<int> saldoDisponivelFonte(
    int fonteId, {
    int? setorId,
    int? ignorarLancamentoId,
  }) =>
      _repository.calcularSaldoFonte(
        fonteId,
        setorId: setorId,
        ignorarLancamentoId: ignorarLancamentoId,
      );

  Future<int?> salvar(Lancamento lancamento) async {
    erro.value = null;
    try {
      final id = await _repository.salvar(lancamento);
      await carregar();
      return id;
    } catch (e) {
      erro.value = e.toString();
      return null;
    }
  }

  Future<String?> excluir(Lancamento lancamento) async {
    erro.value = null;
    try {
      if (lancamento.id != null) {
        final anexos =
            await _comprovanteRepository.listarPorLancamento(lancamento.id!);
        for (final anexo in anexos) {
          await _arquivoService.removerArquivoFisico(anexo);
        }
      }
      await _repository.excluir(lancamento);
      await carregar();
      return null;
    } catch (e) {
      final msg = e.toString();
      erro.value = msg;
      return msg;
    }
  }

  Future<List<Comprovante>> listarComprovantes(int lancamentoId) =>
      _comprovanteRepository.listarPorLancamento(lancamentoId);

  /// Anexa múltiplos comprovantes de uma vez. Retorna quantos foram
  /// gravados; arquivos inválidos são ignorados individualmente e o
  /// primeiro erro fica registrado em [erro] se nada for anexado.
  Future<int> anexarComprovantes(int lancamentoId) async {
    erro.value = null;
    try {
      final arquivos = await _arquivoService.selecionarArquivosComprovante();
      if (arquivos.isEmpty) return 0;

      var anexados = 0;
      String? ultimoErro;
      for (final arquivo in arquivos) {
        try {
          final comprovante = await _arquivoService.importarParaLancamento(
            lancamentoId: lancamentoId,
            arquivoOrigem: arquivo,
          );
          await _comprovanteRepository.inserir(comprovante);
          anexados++;
        } catch (e) {
          ultimoErro = e.toString();
        }
      }

      await carregar();
      if (anexados == 0 && ultimoErro != null) {
        erro.value = ultimoErro;
      }
      return anexados;
    } catch (e) {
      erro.value = e.toString();
      return 0;
    }
  }

  Future<String?> removerComprovante(Comprovante comprovante) async {
    erro.value = null;
    try {
      await _comprovanteRepository.excluir(comprovante);
      await _arquivoService.removerArquivoFisico(comprovante);
      await carregar();
      return null;
    } catch (e) {
      final msg = e.toString();
      erro.value = msg;
      return msg;
    }
  }
}

