import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presta_contas/core/utils/brl_currency_input_formatter.dart';

void main() {
  const fmt = BrlCurrencyInputFormatter();

  /// Simula a cadeia real de inputFormatters do campo Valor:
  /// digitsOnly -> BrlCurrencyInputFormatter.
  TextEditingValue run(TextEditingValue oldV, TextEditingValue newV) {
    final afterDigits = FilteringTextInputFormatter.digitsOnly
        .formatEditUpdate(oldV, newV);
    return fmt.formatEditUpdate(oldV, afterDigits);
  }

  test('apagar todo o conteúdo volta para 0,00', () {
    const old = TextEditingValue(
      text: '1.234,56',
      selection: TextSelection.collapsed(offset: 8),
    );
    const cleared = TextEditingValue(
      text: '',
      selection: TextSelection.collapsed(offset: 0),
    );
    expect(run(old, cleared).text, '0,00');
  });

  test('digitar 123456 gera 1.234,56', () {
    const old = TextEditingValue(
      text: '0,00',
      selection: TextSelection.collapsed(offset: 4),
    );
    const typed = TextEditingValue(
      text: '0,00123456',
      selection: TextSelection.collapsed(offset: 10),
    );
    final result = run(old, typed);
    expect(result.text, '1.234,56');
  });

  test('backspace remove dígito de centavos', () {
    const old = TextEditingValue(
      text: '0,05',
      selection: TextSelection.collapsed(offset: 4),
    );
    const edited = TextEditingValue(
      text: '0,0',
      selection: TextSelection.collapsed(offset: 3),
    );
    expect(run(old, edited).text, '0,00');
  });

  test('backspace repetido até o fim permanece em 0,00', () {
    // Simula apagar "9,99" dígito a dígito até não sobrar nada.
    var valor = '9,99';
    var cursor = valor.length;
    for (var i = 0; i < 10; i++) {
      if (cursor <= 0) break;
      final newText = valor.substring(0, cursor - 1);
      final result = run(
        TextEditingValue(
          text: valor,
          selection: TextSelection.collapsed(offset: cursor),
        ),
        TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: cursor - 1),
        ),
      );
      valor = result.text;
      cursor = result.selection.extentOffset;
    }
    expect(valor, '0,00');
  });

  test('backspace em 0,02 vai para 0,00 com cursor no final', () {
    const old = TextEditingValue(
      text: '0,02',
      selection: TextSelection.collapsed(offset: 4),
    );
    const edited = TextEditingValue(
      text: '0,0',
      selection: TextSelection.collapsed(offset: 3),
    );
    final result = run(old, edited);
    expect(result.text, '0,00');
    expect(result.selection.extentOffset, result.text.length);
  });

  test('cola valor com separadores pt-BR', () {
    const old = TextEditingValue(
      text: '0,00',
      selection: TextSelection.collapsed(offset: 4),
    );
    const pasted = TextEditingValue(
      text: '1234,56',
      selection: TextSelection.collapsed(offset: 7),
    );
    expect(run(old, pasted).text, '1.234,56');
  });
}
