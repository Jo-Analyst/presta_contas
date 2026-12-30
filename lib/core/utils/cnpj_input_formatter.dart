import 'package:flutter/services.dart';

/// Formatter de CNPJ com máscara `00.000.000/0000-00`.
///
/// Aceita no máximo 14 dígitos e insere pontos, barra e hífen
/// automaticamente conforme o usuário digita.
class CnpjInputFormatter extends TextInputFormatter {
  const CnpjInputFormatter();

  static final RegExp _nonDigit = RegExp(r'\D');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(_nonDigit, '');
    if (digits.length > 14) {
      digits = digits.substring(0, 14);
    }

    final formatted = _mask(digits);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  static String _mask(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      buffer.write(digits[i]);
      if (i == 1 || i == 4) buffer.write('.');
      if (i == 7) buffer.write('/');
      if (i == 11) buffer.write('-');
    }
    return buffer.toString();
  }
}
