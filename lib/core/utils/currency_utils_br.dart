import 'package:intl/intl.dart';

/// Utilitário monetário em Real (BRL) usando centavos inteiros (`int`)
/// para evitar erros de ponto flutuante em auditoria e prestação de contas.
class CurrencyUtilsBr {
  CurrencyUtilsBr._();

  static final NumberFormat _brlFormat = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
    decimalDigits: 2,
  );

  static final NumberFormat _plainFormat = NumberFormat('#,##0.00', 'pt_BR');

  /// Formata centavos inteiros como `R$ 1.234,56`.
  static String formatCentavos(int centavos) => _brlFormat.format(centavos / 100);

  /// Formata centavos sem o símbolo `R$`.
  static String formatCentavosSemSimbolo(int centavos) =>
      _plainFormat.format(centavos / 100);

  /// Converte entrada textual brasileira (`1.234,56`, `1234,56`, `1234.56`) em centavos.
  /// Retorna `null` se a string não for um número válido.
  static int? parseCentavos(String input) {
    var cleaned = input
        .trim()
        .replaceAll('R\$', '')
        .replaceAll(' ', '')
        .replaceAll('\u00A0', '');
    if (cleaned.isEmpty) return null;

    final hasComma = cleaned.contains(',');
    final hasDot = cleaned.contains('.');

    if (hasComma && hasDot) {
      // Formato pt-BR: 1.234,56 -> remove pontos e troca vírgula por ponto.
      if (cleaned.lastIndexOf(',') > cleaned.lastIndexOf('.')) {
        cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
      } else {
        cleaned = cleaned.replaceAll(',', '');
      }
    } else if (hasComma) {
      cleaned = cleaned.replaceAll(',', '.');
    }

    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) return null;
    return (parsed * 100).round();
  }
}

