import '../../core/database/database_helper.dart';
import '../../models/auditoria_registro.dart';

class AuditoriaRepository {
  AuditoriaRepository(this._dbHelper);

  final DatabaseHelper _dbHelper;

  Future<void> registrar({
    required String tabela,
    required int? registroId,
    required String acao,
    required String resumo,
  }) async {
    final db = await _dbHelper.database;
    await db.insert('auditoria_logs', {
      'tabela': tabela,
      'registro_id': registroId,
      'acao': acao,
      'resumo': resumo,
      'criado_em': DateTime.now().toIso8601String(),
    });
  }

  Future<List<AuditoriaRegistro>> listarRecentes({int limite = 100}) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'auditoria_logs',
      orderBy: 'criado_em DESC, id DESC',
      limit: limite,
    );
    return rows.map(AuditoriaRegistro.fromMap).toList();
  }
}

