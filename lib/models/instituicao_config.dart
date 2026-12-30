/// Dados institucionais do órgão/unidade, persistidos na tabela
/// `instituicao_config` (linha única `id = 1`). Substituem as variáveis
/// de `.env` usadas anteriormente no cabeçalho dos relatórios PDF.
class InstituicaoConfig {
  const InstituicaoConfig({
    this.id,
    required this.orgao,
    required this.unidade,
    required this.municipioUf,
    required this.cnpj,
    this.atualizadoEm,
  });

  final int? id;
  final String orgao;
  final String unidade;
  final String municipioUf;
  final String cnpj;
  final String? atualizadoEm;

  /// CNPJ contém exatamente 14 dígitos (máscara `00.000.000/0000-00`).
  bool get cnpjValido => cnpjDigitos.length == 14;

  String get cnpjDigitos => cnpj.replaceAll(RegExp(r'\D'), '');

  /// Indica se todos os dados exigidos pelo cabeçalho institucional do PDF
  /// estão preenchidos.
  bool get completa =>
      orgao.trim().isNotEmpty &&
      unidade.trim().isNotEmpty &&
      municipioUf.trim().isNotEmpty &&
      cnpjValido;

  Map<String, Object?> toMap() {
    return {
      'id': id ?? 1,
      'orgao': orgao.trim(),
      'unidade': unidade.trim(),
      'municipio_uf': municipioUf.trim(),
      'cnpj': cnpj.trim(),
      'atualizado_em': DateTime.now().toIso8601String(),
    };
  }

  factory InstituicaoConfig.fromMap(Map<String, Object?> map) {
    return InstituicaoConfig(
      id: map['id'] as int?,
      orgao: map['orgao'] as String? ?? '',
      unidade: map['unidade'] as String? ?? '',
      municipioUf: map['municipio_uf'] as String? ?? '',
      cnpj: map['cnpj'] as String? ?? '',
      atualizadoEm: map['atualizado_em'] as String?,
    );
  }
}
