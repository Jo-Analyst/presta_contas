enum TipoPeriodo {
  ano('ano', 'Ano inteiro'),
  mesAno('mesAno', 'Mês / Ano'),
  intervalo('intervalo', 'Intervalo livre');

  const TipoPeriodo(this.codigo, this.label);

  final String codigo;
  final String label;
}

