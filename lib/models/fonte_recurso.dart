class FonteRecurso {
  const FonteRecurso({
    this.id,
    required this.nome,
    required this.codigo,
    this.descricao,
    this.ativo = true,
    this.criadoEm,
  });

  final int? id;
  final String nome;
  final String codigo;
  final String? descricao;
  final bool ativo;
  final String? criadoEm;

  String get rotuloExibicao => '$codigo - $nome';

  FonteRecurso copyWith({
    int? id,
    String? nome,
    String? codigo,
    String? descricao,
    bool? ativo,
    String? criadoEm,
  }) {
    return FonteRecurso(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      codigo: codigo ?? this.codigo,
      descricao: descricao ?? this.descricao,
      ativo: ativo ?? this.ativo,
      criadoEm: criadoEm ?? this.criadoEm,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'nome': nome.trim(),
      'codigo': codigo.trim().toUpperCase(),
      'descricao': descricao?.trim().isEmpty ?? true ? null : descricao!.trim(),
      'ativo': ativo ? 1 : 0,
      'criado_em': criadoEm ?? DateTime.now().toIso8601String(),
    };
  }

  factory FonteRecurso.fromMap(Map<String, Object?> map) {
    return FonteRecurso(
      id: map['id'] as int?,
      nome: map['nome'] as String,
      codigo: map['codigo'] as String,
      descricao: map['descricao'] as String?,
      ativo: (map['ativo'] as int? ?? 1) == 1,
      criadoEm: map['criado_em'] as String?,
    );
  }
}

