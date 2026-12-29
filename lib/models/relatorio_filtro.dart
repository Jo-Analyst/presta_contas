import '../core/errors/app_exception.dart';
import '../core/utils/date_utils_br.dart';
import 'tipo_periodo.dart';

/// Filtros obrigatórios para emissão do relatório PDF de prestação de contas.
class RelatorioFiltro {
  const RelatorioFiltro({
    this.setorId,
    this.fonteId,
    required this.tipoPeriodo,
    required this.ano,
    this.mes,
    this.dataInicioCustom,
    this.dataFimCustom,
    this.incluirComprovantes = false,
  });

  /// `null` = consolidado geral agrupado por setor.
  final int? setorId;

  /// `null` = todas as fontes de recurso.
  final int? fonteId;

  final TipoPeriodo tipoPeriodo;
  final int ano;
  final int? mes;
  final DateTime? dataInicioCustom;
  final DateTime? dataFimCustom;
  final bool incluirComprovantes;

  bool get isConsolidado => setorId == null;

  DateTime get dataInicio {
    switch (tipoPeriodo) {
      case TipoPeriodo.ano:
        return DateUtilsBr.startOfYear(ano);
      case TipoPeriodo.mesAno:
        final m = mes ?? 1;
        return DateUtilsBr.startOfMonth(ano, m);
      case TipoPeriodo.intervalo:
        if (dataInicioCustom == null) {
          throw const ValidationException('Informe a data inicial do período.');
        }
        return DateUtilsBr.dateOnly(dataInicioCustom!);
    }
  }

  DateTime get dataFim {
    switch (tipoPeriodo) {
      case TipoPeriodo.ano:
        return DateUtilsBr.endOfYear(ano);
      case TipoPeriodo.mesAno:
        final m = mes ?? 1;
        return DateUtilsBr.endOfMonth(ano, m);
      case TipoPeriodo.intervalo:
        if (dataFimCustom == null) {
          throw const ValidationException('Informe a data final do período.');
        }
        return DateUtilsBr.dateOnly(dataFimCustom!);
    }
  }

  String get dataInicioIso => DateUtilsBr.toIso(dataInicio);
  String get dataFimIso => DateUtilsBr.toIso(dataFim);

  String get rotuloPeriodoBr {
    return switch (tipoPeriodo) {
      TipoPeriodo.ano =>
        'Exercício $ano (${DateUtilsBr.formatIntervaloBr(dataInicio, dataFim)})',
      TipoPeriodo.mesAno =>
        '${DateUtilsBr.toMesAnoLabel(ano, mes ?? 1)} (${DateUtilsBr.formatIntervaloBr(dataInicio, dataFim)})',
      TipoPeriodo.intervalo =>
        DateUtilsBr.formatIntervaloBr(dataInicio, dataFim),
    };
  }

  /// Sufixo seguro para nome de arquivo (usa `dd-MM-yyyy`, nunca `/`).
  String get sufixoPeriodoArquivo =>
      DateUtilsBr.formatIntervaloArquivo(dataInicio, dataFim);

  void validar() {
    if (tipoPeriodo == TipoPeriodo.mesAno) {
      final m = mes;
      if (m == null || m < 1 || m > 12) {
        throw const ValidationException('Selecione um mês válido (1 a 12).');
      }
    }
    if (tipoPeriodo == TipoPeriodo.intervalo) {
      if (dataInicioCustom == null || dataFimCustom == null) {
        throw const ValidationException(
          'Informe a data inicial e a data final do intervalo.',
        );
      }
      if (dataFim.isBefore(dataInicio)) {
        throw const ValidationException(
          'A data final não pode ser anterior à data inicial.',
        );
      }
    }
  }

  RelatorioFiltro copyWith({
    int? setorId,
    bool limparSetor = false,
    int? fonteId,
    bool limparFonte = false,
    TipoPeriodo? tipoPeriodo,
    int? ano,
    int? mes,
    DateTime? dataInicioCustom,
    DateTime? dataFimCustom,
    bool? incluirComprovantes,
  }) {
    return RelatorioFiltro(
      setorId: limparSetor ? null : (setorId ?? this.setorId),
      fonteId: limparFonte ? null : (fonteId ?? this.fonteId),
      tipoPeriodo: tipoPeriodo ?? this.tipoPeriodo,
      ano: ano ?? this.ano,
      mes: mes ?? this.mes,
      dataInicioCustom: dataInicioCustom ?? this.dataInicioCustom,
      dataFimCustom: dataFimCustom ?? this.dataFimCustom,
      incluirComprovantes: incluirComprovantes ?? this.incluirComprovantes,
    );
  }
}

