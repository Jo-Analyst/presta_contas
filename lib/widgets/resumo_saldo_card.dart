import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/currency_utils_br.dart';
import '../models/relatorio_dados.dart';

class ResumoSaldoGrid extends StatelessWidget {
  const ResumoSaldoGrid({
    super.key,
    required this.resumo,
  });

  final ResumoSaldo resumo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cards = [
      _KpiItem(
        titulo: 'Saldo Anterior',
        valor: CurrencyUtilsBr.formatCentavos(resumo.saldoAnteriorCentavos),
        icon: Icons.history_rounded,
        cor: theme.colorScheme.onSurfaceVariant,
      ),
      _KpiItem(
        titulo: 'Entradas',
        valor: CurrencyUtilsBr.formatCentavos(resumo.totalEntradasCentavos),
        icon: Icons.arrow_downward_rounded,
        cor: AppTheme.entradaColor,
      ),
      _KpiItem(
        titulo: 'Saídas',
        valor: CurrencyUtilsBr.formatCentavos(resumo.totalSaidasCentavos),
        icon: Icons.arrow_upward_rounded,
        cor: AppTheme.saidaColor,
      ),
      _KpiItem(
        titulo: 'Saldo Final',
        valor: CurrencyUtilsBr.formatCentavos(resumo.saldoFinalCentavos),
        icon: Icons.account_balance_wallet_rounded,
        cor: resumo.saldoFinalCentavos < 0
            ? AppTheme.saldoNegativoColor
            : theme.colorScheme.primary,
        destaque: true,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 700;
        if (isWide) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: _KpiCard(item: cards[i])),
              ],
            ],
          );
        }
        return GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.15,
          children: cards.map((item) => _KpiCard(item: item)).toList(),
        );
      },
    );
  }
}

class _KpiItem {
  const _KpiItem({
    required this.titulo,
    required this.valor,
    required this.icon,
    required this.cor,
    this.destaque = false,
  });

  final String titulo;
  final String valor;
  final IconData icon;
  final Color cor;
  final bool destaque;
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.item});

  final _KpiItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: item.destaque ? scheme.primaryContainer.withValues(alpha: 0.45) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(item.icon, size: 16, color: item.cor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.titulo,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                item.valor,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: item.cor,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

