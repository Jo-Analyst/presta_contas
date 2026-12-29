import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:presta_contas/core/utils/currency_utils_br.dart';
import 'package:presta_contas/core/utils/date_utils_br.dart';
import 'package:presta_contas/models/relatorio_filtro.dart';
import 'package:presta_contas/models/tipo_periodo.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  group('DateUtilsBr', () {
    test('converte corretamente entre ISO, dd/MM/yyyy e dd-MM-yyyy', () {
      final date = DateTime(2026, 3, 9);

      expect(DateUtilsBr.toIso(date), '2026-03-09');
      expect(DateUtilsBr.toBr(date), '09/03/2026');
      expect(DateUtilsBr.toFileName(date), '09-03-2026');
      expect(DateUtilsBr.isoToBr('2026-03-09'), '09/03/2026');
      expect(DateUtilsBr.isoToFileName('2026-03-09'), '09-03-2026');
      expect(DateUtilsBr.toFileName(date).contains('/'), isFalse);
    });

    test('valida datas ISO e rejeita formato inválido', () {
      expect(DateUtilsBr.parseIso('2026-12-28'), DateTime(2026, 12, 28));
      expect(
        () => DateUtilsBr.parseIso('28/12/2026'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => DateUtilsBr.parseIso('2026-02-30'),
        throwsA(isA<FormatException>()),
      );
    });

    test('gera sufixo de arquivo de período sem barra', () {
      const filtro = RelatorioFiltro(
        tipoPeriodo: TipoPeriodo.mesAno,
        ano: 2026,
        mes: 2,
      );

      expect(filtro.dataInicioIso, '2026-02-01');
      expect(filtro.dataFimIso, '2026-02-28');
      expect(filtro.sufixoPeriodoArquivo, '01-02-2026_a_28-02-2026');
      expect(filtro.sufixoPeriodoArquivo.contains('/'), isFalse);
      expect(filtro.rotuloPeriodoBr, contains('01/02/2026 a 28/02/2026'));
    });
  });

  group('CurrencyUtilsBr', () {
    test('faz parse e formatação exata em centavos', () {
      expect(CurrencyUtilsBr.parseCentavos('1.234,56'), 123456);
      expect(CurrencyUtilsBr.parseCentavos('R\$ 99,90'), 9990);
      expect(CurrencyUtilsBr.parseCentavos('500'), 50000);
      expect(CurrencyUtilsBr.parseCentavos('inválido'), isNull);
      expect(CurrencyUtilsBr.formatCentavos(123456), contains('1.234,56'));
    });
  });
}

