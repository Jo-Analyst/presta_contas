import '../core/utils/date_utils_br.dart';

/// Modos de período suportados pela barra de filtros do Dashboard.
enum TipoPeriodoDashboard {
  ano('Ano'),
  mesAno('Mês/Ano'),
  intervalo('Intervalo'),
  tudo('Tudo');

  const TipoPeriodoDashboard(this.label);

  final String label;
}

/// Período selecionado no Dashboard (independente dos filtros da tela de
/// Lançamentos). Equivale a um intervalo `[dataInicio, dataFim]` opcional:
/// `tudo` não aplica limite de datas.
class DashboardPeriodo {
  const DashboardPeriodo({
    required this.tipo,
    this.ano,
    this.mes,
    this.inicioCustom,
    this.fimCustom,
  });

  /// Estado inicial exigido: ano atual selecionado por padrão.
  factory DashboardPeriodo.anoAtual() {
    final agora = DateTime.now();
    return DashboardPeriodo(
      tipo: TipoPeriodoDashboard.ano,
      ano: agora.year,
      mes: agora.month,
    );
  }

  final TipoPeriodoDashboard tipo;
  final int? ano;
  final int? mes;
  final DateTime? inicioCustom;
  final DateTime? fimCustom;

  /// Início do período em ISO `yyyy-MM-dd`, ou `null` quando "Tudo".
  String? get dataInicioIso {
    switch (tipo) {
      case TipoPeriodoDashboard.ano:
        return DateUtilsBr.toIso(DateUtilsBr.startOfYear(ano ?? _anoAtual));
      case TipoPeriodoDashboard.mesAno:
        return DateUtilsBr.toIso(
          DateUtilsBr.startOfMonth(ano ?? _anoAtual, mes ?? _mesAtual),
        );
      case TipoPeriodoDashboard.intervalo:
        final ini = inicioCustom;
        return ini == null ? null : DateUtilsBr.toIso(ini);
      case TipoPeriodoDashboard.tudo:
        return null;
    }
  }

  /// Fim do período em ISO `yyyy-MM-dd`, ou `null` quando "Tudo".
  String? get dataFimIso {
    switch (tipo) {
      case TipoPeriodoDashboard.ano:
        return DateUtilsBr.toIso(DateUtilsBr.endOfYear(ano ?? _anoAtual));
      case TipoPeriodoDashboard.mesAno:
        return DateUtilsBr.toIso(
          DateUtilsBr.endOfMonth(ano ?? _anoAtual, mes ?? _mesAtual),
        );
      case TipoPeriodoDashboard.intervalo:
        final fim = fimCustom;
        return fim == null ? null : DateUtilsBr.toIso(fim);
      case TipoPeriodoDashboard.tudo:
        return null;
    }
  }

  /// Rótulo amigável exibido no Dashboard.
  String get rotuloBr {
    switch (tipo) {
      case TipoPeriodoDashboard.ano:
        return 'Exercício ${ano ?? _anoAtual}';
      case TipoPeriodoDashboard.mesAno:
        return DateUtilsBr.toMesAnoLabel(ano ?? _anoAtual, mes ?? _mesAtual);
      case TipoPeriodoDashboard.intervalo:
        final ini = inicioCustom;
        final fim = fimCustom;
        if (ini == null || fim == null) return 'Intervalo personalizado';
        return DateUtilsBr.formatIntervaloBr(ini, fim);
      case TipoPeriodoDashboard.tudo:
        return 'Todo o período';
    }
  }

  DashboardPeriodo copyWith({
    TipoPeriodoDashboard? tipo,
    int? ano,
    int? mes,
    DateTime? inicioCustom,
    DateTime? fimCustom,
    bool limparIntervalo = false,
  }) {
    return DashboardPeriodo(
      tipo: tipo ?? this.tipo,
      ano: ano ?? this.ano,
      mes: mes ?? this.mes,
      inicioCustom: limparIntervalo
          ? null
          : (inicioCustom ?? this.inicioCustom),
      fimCustom: limparIntervalo ? null : (fimCustom ?? this.fimCustom),
    );
  }

  static int get _anoAtual => DateTime.now().year;
  static int get _mesAtual => DateTime.now().month;
}
