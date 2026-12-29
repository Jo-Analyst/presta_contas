import '../../core/database/database_helper.dart';
import '../../models/comprovante.dart';
import 'auditoria_repository.dart';

class ComprovanteRepository {
  ComprovanteRepository(this._dbHelper, this._auditoriaRepository);

  final DatabaseHelper _dbHelper;
  final AuditoriaRepository _auditoriaRepository;

  Future<List<Comprovante>> listarPorLancamento(int lancamentoId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'comprovantes',
      where: 'lancamento_id = ?',
      whereArgs: [lancamentoId],
      orderBy: 'id ASC',
    );
    return rows.map(Comprovante.fromMap).toList();
  }

  Future<Map<int, List<Comprovante>>> listarPorLancamentos(
    List<int> lancamentoIds,
  ) async {
    if (lancamentoIds.isEmpty) return {};
    final db = await _dbHelper.database;
    final placeholders = List.filled(lancamentoIds.length, '?').join(',');
    final rows = await db.query(
      'comprovantes',
      where: 'lancamento_id IN ($placeholders)',
      whereArgs: lancamentoIds,
      orderBy: 'lancamento_id ASC, id ASC',
    );

    final map = <int, List<Comprovante>>{};
    for (final row in rows) {
      final item = Comprovante.fromMap(row);
      map.putIfAbsent(item.lancamentoId, () => []).add(item);
    }
    return map;
  }

  Future<int> inserir(Comprovante comprovante) async {
    final db = await _dbHelper.database;
    final id = await db.insert('comprovantes', comprovante.toMap());
    await _auditoriaRepository.registrar(
      tabela: 'comprovantes',
      registroId: id,
      acao: 'INSERT',
      resumo:
          'Comprovante anexado ao lançamento #${comprovante.lancamentoId}: ${comprovante.nomeOriginal}',
    );
    return id;
  }

  Future<void> excluir(Comprovante comprovante) async {
    if (comprovante.id == null) return;
    final db = await _dbHelper.database;
    await db.delete(
      'comprovantes',
      where: 'id = ?',
      whereArgs: [comprovante.id],
    );
    await _auditoriaRepository.registrar(
      tabela: 'comprovantes',
      registroId: comprovante.id,
      acao: 'DELETE',
      resumo:
          'Comprovante removido do lançamento #${comprovante.lancamentoId}: ${comprovante.nomeOriginal}',
    );
  }
}

