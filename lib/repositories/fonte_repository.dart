import 'package:sqflite/sqflite.dart';

import '../../core/database/database_helper.dart';
import '../../core/errors/app_exception.dart';
import '../../models/fonte_recurso.dart';
import 'auditoria_repository.dart';

class FonteRepository {
  FonteRepository(this._dbHelper, this._auditoriaRepository);

  final DatabaseHelper _dbHelper;
  final AuditoriaRepository _auditoriaRepository;

  Future<List<FonteRecurso>> listar({bool apenasAtivas = false}) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'fontes',
      where: apenasAtivas ? 'ativo = 1' : null,
      orderBy: 'codigo ASC, nome ASC',
    );
    return rows.map(FonteRecurso.fromMap).toList();
  }

  Future<FonteRecurso?> buscarPorId(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'fontes',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return FonteRecurso.fromMap(rows.first);
  }

  Future<int> salvar(FonteRecurso fonte) async {
    if (fonte.nome.trim().isEmpty || fonte.codigo.trim().isEmpty) {
      throw const ValidationException(
        'Código e nome da fonte de recurso são obrigatórios.',
      );
    }

    final db = await _dbHelper.database;
    try {
      if (fonte.id == null) {
        final id = await db.insert('fontes', fonte.toMap());
        await _auditoriaRepository.registrar(
          tabela: 'fontes',
          registroId: id,
          acao: 'INSERT',
          resumo:
              'Fonte cadastrada: ${fonte.codigo.toUpperCase()} - ${fonte.nome}',
        );
        return id;
      } else {
        await db.update(
          'fontes',
          fonte.toMap(),
          where: 'id = ?',
          whereArgs: [fonte.id],
        );
        await _auditoriaRepository.registrar(
          tabela: 'fontes',
          registroId: fonte.id,
          acao: 'UPDATE',
          resumo:
              'Fonte atualizada: ${fonte.codigo.toUpperCase()} - ${fonte.nome}',
        );
        return fonte.id!;
      }
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw const ValidationException(
          'Já existe uma fonte cadastrada com esse código ou nome.',
        );
      }
      throw DatabaseAppException('Erro ao salvar fonte de recurso.', cause: e);
    }
  }

  Future<void> excluir(FonteRecurso fonte) async {
    if (fonte.id == null) return;
    final db = await _dbHelper.database;

    final vinculados = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM lancamentos WHERE fonte_id = ?',
      [fonte.id],
    );
    final total = (vinculados.first['total'] as int?) ?? 0;
    if (total > 0) {
      throw ValidationException(
        'Não é possível excluir a fonte "${fonte.nome}" porque existem '
        '$total lançamento(s) vinculados. Inative-a ou remova os lançamentos.',
      );
    }

    try {
      await db.delete('fontes', where: 'id = ?', whereArgs: [fonte.id]);
      await _auditoriaRepository.registrar(
        tabela: 'fontes',
        registroId: fonte.id,
        acao: 'DELETE',
        resumo: 'Fonte excluída: ${fonte.codigo} - ${fonte.nome}',
      );
    } on DatabaseException catch (e) {
      throw DatabaseAppException('Erro ao excluir fonte de recurso.', cause: e);
    }
  }

  Future<void> alternarAtiva(FonteRecurso fonte, bool ativo) async {
    if (fonte.id == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'fontes',
      {'ativo': ativo ? 1 : 0},
      where: 'id = ?',
      whereArgs: [fonte.id],
    );
    await _auditoriaRepository.registrar(
      tabela: 'fontes',
      registroId: fonte.id,
      acao: 'UPDATE',
      resumo:
          'Fonte ${ativo ? "ativada" : "inativada"}: ${fonte.codigo} - ${fonte.nome}',
    );
  }
}

