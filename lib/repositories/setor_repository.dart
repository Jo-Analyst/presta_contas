import 'package:sqflite/sqflite.dart';

import '../../core/database/database_helper.dart';
import '../../core/errors/app_exception.dart';
import '../../models/setor.dart';
import 'auditoria_repository.dart';

class SetorRepository {
  SetorRepository(this._dbHelper, this._auditoriaRepository);

  final DatabaseHelper _dbHelper;
  final AuditoriaRepository _auditoriaRepository;

  Future<List<Setor>> listar({bool apenasAtivos = false}) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'setores',
      where: apenasAtivos ? 'ativo = 1' : null,
      orderBy: 'sigla ASC, nome ASC',
    );
    return rows.map(Setor.fromMap).toList();
  }

  Future<Setor?> buscarPorId(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'setores',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Setor.fromMap(rows.first);
  }

  Future<int> salvar(Setor setor) async {
    if (setor.nome.trim().isEmpty || setor.sigla.trim().isEmpty) {
      throw const ValidationException('Nome e sigla do setor são obrigatórios.');
    }
    if (setor.responsavelNome.trim().isEmpty) {
      throw const ValidationException(
        'O nome do responsável do setor é obrigatório para assinatura.',
      );
    }

    final db = await _dbHelper.database;
    try {
      if (setor.id == null) {
        final id = await db.insert('setores', setor.toMap());
        await _auditoriaRepository.registrar(
          tabela: 'setores',
          registroId: id,
          acao: 'INSERT',
          resumo: 'Setor cadastrado: ${setor.sigla.toUpperCase()} - ${setor.nome}',
        );
        return id;
      } else {
        await db.update(
          'setores',
          setor.toMap(),
          where: 'id = ?',
          whereArgs: [setor.id],
        );
        await _auditoriaRepository.registrar(
          tabela: 'setores',
          registroId: setor.id,
          acao: 'UPDATE',
          resumo: 'Setor atualizado: ${setor.sigla.toUpperCase()} - ${setor.nome}',
        );
        return setor.id!;
      }
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw const ValidationException(
          'Já existe um setor cadastrado com esse nome ou sigla.',
        );
      }
      throw DatabaseAppException('Erro ao salvar setor.', cause: e);
    }
  }

  Future<void> excluir(Setor setor) async {
    if (setor.id == null) return;
    final db = await _dbHelper.database;

    final vinculados = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM lancamentos WHERE setor_id = ?',
      [setor.id],
    );
    final total = (vinculados.first['total'] as int?) ?? 0;
    if (total > 0) {
      throw ValidationException(
        'Não é possível excluir o setor "${setor.nome}" porque existem '
        '$total lançamento(s) vinculados. Inative-o ou remova os lançamentos.',
      );
    }

    try {
      await db.delete('setores', where: 'id = ?', whereArgs: [setor.id]);
      await _auditoriaRepository.registrar(
        tabela: 'setores',
        registroId: setor.id,
        acao: 'DELETE',
        resumo: 'Setor excluído: ${setor.sigla} - ${setor.nome}',
      );
    } on DatabaseException catch (e) {
      throw DatabaseAppException('Erro ao excluir setor.', cause: e);
    }
  }

  Future<void> alternarAtivo(Setor setor, bool ativo) async {
    if (setor.id == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'setores',
      {'ativo': ativo ? 1 : 0},
      where: 'id = ?',
      whereArgs: [setor.id],
    );
    await _auditoriaRepository.registrar(
      tabela: 'setores',
      registroId: setor.id,
      acao: 'UPDATE',
      resumo:
          'Setor ${ativo ? "ativado" : "inativado"}: ${setor.sigla} - ${setor.nome}',
    );
  }
}

