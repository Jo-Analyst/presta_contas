class Setor {
  const Setor({
    this.id,
    required this.nome,
    required this.sigla,
    required this.responsavelNome,
    required this.responsavelCargo,
    this.responsavelMatricula,
    this.ativo = true,
    this.criadoEm,
  });

  final int? id;
  final String nome;
  final String sigla;
  final String responsavelNome;
  final String responsavelCargo;
  final String? responsavelMatricula;
  final bool ativo;
  final String? criadoEm;

  String get rotuloExibicao => '$sigla - $nome';

  Setor copyWith({
    int? id,
    String? nome,
    String? sigla,
    String? responsavelNome,
    String? responsavelCargo,
    String? responsavelMatricula,
    bool? ativo,
    String? criadoEm,
  }) {
    return Setor(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      sigla: sigla ?? this.sigla,
      responsavelNome: responsavelNome ?? this.responsavelNome,
      responsavelCargo: responsavelCargo ?? this.responsavelCargo,
      responsavelMatricula: responsavelMatricula ?? this.responsavelMatricula,
      ativo: ativo ?? this.ativo,
      criadoEm: criadoEm ?? this.criadoEm,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'nome': nome.trim(),
      'sigla': sigla.trim().toUpperCase(),
      'responsavel_nome': responsavelNome.trim(),
      'responsavel_cargo': responsavelCargo.trim(),
      'responsavel_matricula': responsavelMatricula?.trim().isEmpty ?? true
          ? null
          : responsavelMatricula!.trim(),
      'ativo': ativo ? 1 : 0,
      'criado_em': criadoEm ?? DateTime.now().toIso8601String(),
    };
  }

  factory Setor.fromMap(Map<String, Object?> map) {
    return Setor(
      id: map['id'] as int?,
      nome: map['nome'] as String,
      sigla: map['sigla'] as String,
      responsavelNome: map['responsavel_nome'] as String,
      responsavelCargo: map['responsavel_cargo'] as String,
      responsavelMatricula: map['responsavel_matricula'] as String?,
      ativo: (map['ativo'] as int? ?? 1) == 1,
      criadoEm: map['criado_em'] as String?,
    );
  }
}

