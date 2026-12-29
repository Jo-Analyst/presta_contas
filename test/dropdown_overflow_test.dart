import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('dropdown with long item does not overflow', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: DropdownButtonFormField<int?>(
                initialValue: null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Setor'),
                items: const [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(
                      'Todos os setores',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem<int?>(
                    value: 1,
                    child: Text(
                      'SECRETARIA DE ESTADO DA FAZENDA E PLANEJAMENTO '
                      'ORCAMENTARIO E FINANCEIRO',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
