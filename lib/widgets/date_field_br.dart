import 'package:flutter/material.dart';

import '../core/utils/date_utils_br.dart';

/// Seletor de data padronizado em `pt_BR` com exibição obrigatória `dd/MM/yyyy`.
class DateFieldBr extends StatelessWidget {
  const DateFieldBr({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.enabled = true,
  });

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool enabled;

  Future<void> _abrirPicker(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: firstDate ?? DateTime(2000, 1, 1),
      lastDate: lastDate ?? DateTime(2100, 12, 31),
      locale: const Locale('pt', 'BR'),
      helpText: label,
      cancelText: 'Cancelar',
      confirmText: 'Selecionar',
    );
    if (picked != null) {
      onChanged(DateUtilsBr.dateOnly(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: enabled ? () => _abrirPicker(context) : null,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
          enabled: enabled,
        ),
        child: Text(DateUtilsBr.toBr(value)),
      ),
    );
  }
}

