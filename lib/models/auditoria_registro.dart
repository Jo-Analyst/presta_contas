class AuditoriaRegistro {
  const AuditoriaRegistro({
    this.id,
    required this.tabela,
    required this.registroId,
    required this.acao,
    required this.resumo,
    required this.criadoEm,
  });

  final int? id;
  final String tabela;
  final int? registroId;
  final String acao;
  final String resumo;
  final String criadoEm;

  factory AuditoriaRegistro.fromMap(Map<String, Object?> map) {
    return AuditoriaRegistro(
      id: map['id'] as int?,
      tabela: map['tabela'] as String,
      registroId: map['registro_id'] as int?,
      acao: map['acao'] as String,
      resumo: map['resumo'] as String,
      criadoEm: map['criado_em'] as String,
    );
  }
}

