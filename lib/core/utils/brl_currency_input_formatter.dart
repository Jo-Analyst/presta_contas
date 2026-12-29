import 'package:flutter/services.dart';

/// Formatter de valor monetário estilo bancário (pt-BR).
///
/// A entrada é tratada como dígitos de centavos e deslocada da direita
/// para a esquerda: digitar `123456` resulta em `1.234,56`.
/// Usa separador de milhar `.` e decimal `,`.
class BrlCurrencyInputFormatter extends TextInputFormatter {
  const BrlCurrencyInputFormatter({this.maxDigits = 12});

  /// Máximo de dígitos aceitos (inclui os 2 dígitos decimais).
  final int maxDigits;

  static final RegExp _nonDigit = RegExp(r'\D');
  static final RegExp _leadingZeros = RegExp(r'^0+');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(_nonDigit, '');
    if (digits.length > maxDigits) {
      digits = digits.substring(0, maxDigits);
    }

    // Campo zerado: mantém a máscara "0,00" com cursor no final.
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '0,00',
        selection: TextSelection.collapsed(offset: 4),
      );
    }

    final formatted = _format(digits);
    // O campo é estilo caixa eletrônico: o cursor fica sempre no final.
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  String _format(String digits) {
    final padded = digits.padLeft(3, '0');
    final intRaw = padded.substring(0, padded.length - 2);
    final intDigits = intRaw.replaceAll(_leadingZeros, '');
    final decDigits = padded.substring(padded.length - 2);
    final intPart = intDigits.isEmpty ? '0' : _groupThousands(intDigits);
    return '$intPart,$decDigits';
  }

  String _groupThousands(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      buffer.write(digits[i]);
      final remaining = digits.length - i;
      if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
    }
    return buffer.toString();
  }
}
