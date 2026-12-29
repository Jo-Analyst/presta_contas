enum TipoMovimento {
  entrada('entrada', 'Entrada'),
  saida('saida', 'Saída');

  const TipoMovimento(this.codigo, this.label);

  final String codigo;
  final String label;

  static TipoMovimento fromCodigo(String value) {
    return switch (value.toLowerCase()) {
      'entrada' => TipoMovimento.entrada,
      'saida' => TipoMovimento.saida,
      _ => throw FormatException('Tipo de movimento inválido: $value'),
    };
  }
}

