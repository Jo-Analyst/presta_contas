import '../core/utils/date_utils_br.dart';
import 'tipo_movimento.dart';

/// Movimentação financeira obrigatoriamente vinculada a um [setorId] (`setores`).
///
/// Datas são persistidas no SQLite em ISO `yyyy-MM-DD` ([dataMovimentoIso]).
/// Valores são armazenados em centavos inteiros ([valorCentavos]).
class Lancamento {
  const Lancamento({
    this.id,
    required this.setorId,
    required this.fonteId,
    required this.dataMovimentoIso,
    required this.tipo,
    required this.valorCentavos,
    required this.descricao,
    this.numeroDocumento,
    this.favorecido,
    this.categoria,
    this.observacao,
    this.criadoEm,
    this.atualizadoEm,
    this.setorNome,
    this.setorSigla,
    this.fonteNome,
    this.fonteCodigo,
    this.totalComprovantes = 0,
  });

  final int? id;
  final int setorId;
  final int fonteId;
  final String dataMovimentoIso;
  final TipoMovimento tipo;
  final int valorCentavos;
  final String descricao;
  final String? numeroDocumento;
  final String? favorecido;
  final String? categoria;
  final String? observacao;
  final String? criadoEm;
  final String? atualizadoEm;

  // Campos derivados por JOIN para exibição em UI e PDF.
  final String? setorNome;
  final String? setorSigla;
  final String? fonteNome;
  final String? fonteCodigo;
  final int totalComprovantes;

  DateTime get dataMovimento => DateUtilsBr.parseIso(dataMovimentoIso);
  String get dataMovimentoBr => DateUtilsBr.isoToBr(dataMovimentoIso);
  double get valorReais => valorCentavos / 100.0;

  int get valorComSinalCentavos =>
      tipo == TipoMovimento.entrada ? valorCentavos : -valorCentavos;

  Lancamento copyWith({
    int? id,
    int? setorId,
    int? fonteId,
    String? dataMovimentoIso,
    TipoMovimento? tipo,
    int? valorCentavos,
    String? descricao,
    String? numeroDocumento,
    String? favorecido,
    String? categoria,
    String? observacao,
    String? criadoEm,
    String? atualizadoEm,
    String? setorNome,
    String? setorSigla,
    String? fonteNome,
    String? fonteCodigo,
    int? totalComprovantes,
  }) {
    return Lancamento(
      id: id ?? this.id,
      setorId: setorId ?? this.setorId,
      fonteId: fonteId ?? this.fonteId,
      dataMovimentoIso: dataMovimentoIso ?? this.dataMovimentoIso,
      tipo: tipo ?? this.tipo,
      valorCentavos: valorCentavos ?? this.valorCentavos,
      descricao: descricao ?? this.descricao,
      numeroDocumento: numeroDocumento ?? this.numeroDocumento,
      favorecido: favorecido ?? this.favorecido,
      categoria: categoria ?? this.categoria,
      observacao: observacao ?? this.observacao,
      criadoEm: criadoEm ?? this.criadoEm,
      atualizadoEm: atualizadoEm ?? this.atualizadoEm,
      setorNome: setorNome ?? this.setorNome,
      setorSigla: setorSigla ?? this.setorSigla,
      fonteNome: fonteNome ?? this.fonteNome,
      fonteCodigo: fonteCodigo ?? this.fonteCodigo,
      totalComprovantes: totalComprovantes ?? this.totalComprovantes,
    );
  }

  Map<String, Object?> toMap() {
    final nowIso = DateTime.now().toIso8601String();
    return {
      if (id != null) 'id': id,
      'setor_id': setorId,
      'fonte_id': fonteId,
      'data_movimento': dataMovimentoIso,
      'tipo': tipo.codigo,
      'valor_centavos': valorCentavos,
      'descricao': descricao.trim(),
      'numero_documento': _nullIfBlank(numeroDocumento),
      'favorecido': _nullIfBlank(favorecido),
      'categoria': _nullIfBlank(categoria),
      'observacao': _nullIfBlank(observacao),
      'criado_em': criadoEm ?? nowIso,
      'atualizado_em': nowIso,
    };
  }

  factory Lancamento.fromMap(Map<String, Object?> map) {
    return Lancamento(
      id: map['id'] as int?,
      setorId: map['setor_id'] as int,
      fonteId: map['fonte_id'] as int,
      dataMovimentoIso: map['data_movimento'] as String,
      tipo: TipoMovimento.fromCodigo(map['tipo'] as String),
      valorCentavos: (map['valor_centavos'] as num).toInt(),
      descricao: map['descricao'] as String,
      numeroDocumento: map['numero_documento'] as String?,
      favorecido: map['favorecido'] as String?,
      categoria: map['categoria'] as String?,
      observacao: map['observacao'] as String?,
      criadoEm: map['criado_em'] as String?,
      atualizadoEm: map['atualizado_em'] as String?,
      setorNome: map['setor_nome'] as String?,
      setorSigla: map['setor_sigla'] as String?,
      fonteNome: map['fonte_nome'] as String?,
      fonteCodigo: map['fonte_codigo'] as String?,
      totalComprovantes: (map['total_comprovantes'] as num?)?.toInt() ?? 0,
    );
  }

  static String? _nullIfBlank(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

