import 'comprovante.dart';
import 'fonte_recurso.dart';
import 'lancamento.dart';
import 'relatorio_filtro.dart';
import 'setor.dart';

class ResumoSaldo {
  const ResumoSaldo({
    required this.saldoAnteriorCentavos,
    required this.totalEntradasCentavos,
    required this.totalSaidasCentavos,
  });

  final int saldoAnteriorCentavos;
  final int totalEntradasCentavos;
  final int totalSaidasCentavos;

  int get saldoFinalCentavos =>
      saldoAnteriorCentavos + totalEntradasCentavos - totalSaidasCentavos;

  int get resultadoPeriodoCentavos =>
      totalEntradasCentavos - totalSaidasCentavos;

  static const ResumoSaldo zero = ResumoSaldo(
    saldoAnteriorCentavos: 0,
    totalEntradasCentavos: 0,
    totalSaidasCentavos: 0,
  );
}

class GrupoSetorRelatorio {
  const GrupoSetorRelatorio({
    required this.setor,
    required this.resumo,
    required this.lancamentos,
  });

  final Setor setor;
  final ResumoSaldo resumo;
  final List<Lancamento> lancamentos;
}

class RelatorioDados {
  const RelatorioDados({
    required this.filtro,
    required this.grupos,
    required this.resumoGeral,
    required this.comprovantesPorLancamento,
    required this.geradoEm,
    this.setorSelecionado,
    this.fonteSelecionada,
  });

  final RelatorioFiltro filtro;
  final Setor? setorSelecionado;
  final FonteRecurso? fonteSelecionada;
  final List<GrupoSetorRelatorio> grupos;
  final ResumoSaldo resumoGeral;
  final Map<int, List<Comprovante>> comprovantesPorLancamento;
  final DateTime geradoEm;

  int get totalLancamentos =>
      grupos.fold(0, (acc, g) => acc + g.lancamentos.length);

  bool get isVazio => totalLancamentos == 0;

  int get totalComprovantes =>
      comprovantesPorLancamento.values.fold(0, (acc, list) => acc + list.length);
}

