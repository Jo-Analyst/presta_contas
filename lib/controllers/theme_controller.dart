import 'package:flutter/material.dart';
import 'package:signals_flutter/signals_flutter.dart';
import 'package:sqflite/sqflite.dart';

import '../core/database/database_helper.dart';

/// Controla o tema do aplicativo (claro, escuro ou padrão do sistema)
/// e persiste a escolha do usuário na tabela `configuracoes` do SQLite.
class ThemeController {
  ThemeController(this._dbHelper);

  final DatabaseHelper _dbHelper;

  static const String _chaveTema = 'tema';

  final mode = signal<ThemeMode>(ThemeMode.system);

  /// Carrega a preferência salva. Em caso de falha, mantém `ThemeMode.system`.
  Future<void> carregar() async {
    try {
      final db = await _dbHelper.database;
      final rows = await db.query(
        'configuracoes',
        where: 'chave = ?',
        whereArgs: [_chaveTema],
        limit: 1,
      );
      if (rows.isEmpty) return;
      mode.value = _fromValor(rows.first['valor'] as String?);
    } catch (_) {
      // Banco indisponível ou migração pendente: usa o padrão do sistema.
    }
  }

  /// Atualiza o tema reativamente e grava a preferência no SQLite.
  Future<void> definir(ThemeMode novoModo) async {
    mode.value = novoModo;
    try {
      final db = await _dbHelper.database;
      await db.insert(
        'configuracoes',
        {'chave': _chaveTema, 'valor': _toValor(novoModo)},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {
      // Falha de persistência não impede a troca visual do tema.
    }
  }

  static String _toValor(ThemeMode modo) => switch (modo) {
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
    ThemeMode.system => 'system',
  };

  static ThemeMode _fromValor(String? valor) => switch (valor) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
}
