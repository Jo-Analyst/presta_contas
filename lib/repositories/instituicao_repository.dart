import 'package:sqflite/sqflite.dart';

import '../core/database/database_helper.dart';
import '../core/errors/app_exception.dart';
import '../models/instituicao_config.dart';
import 'auditoria_repository.dart';

/// Acesso à configuração institucional persistida no SQLite
/// (tabela `instituicao_config`, linha única `id = 1`).
class InstituicaoRepository {
  InstituicaoRepository(this._dbHelper, this._auditoriaRepository);

  final DatabaseHelper _dbHelper;
  final AuditoriaRepository _auditoriaRepository;

  /// Retorna a configuração institucional ou `null` se ainda não cadastrada.
  Future<InstituicaoConfig?> buscar() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'instituicao_config',
      where: 'id = 1',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return InstituicaoConfig.fromMap(rows.first);
  }

  /// Grava (ou atualiza) a configuração institucional na linha única `id = 1`.
  Future<InstituicaoConfig> salvar(InstituicaoConfig config) async {
    if (config.orgao.trim().isEmpty ||
        config.unidade.trim().isEmpty ||
        config.municipioUf.trim().isEmpty) {
      throw const ValidationException(
        'Órgão, unidade e município/UF são obrigatórios.',
      );
    }
    if (!config.cnpjValido) {
      throw const ValidationException(
        'O CNPJ deve conter exatamente 14 dígitos.',
      );
    }

    final db = await _dbHelper.database;
    final salvo = InstituicaoConfig(
      id: 1,
      orgao: config.orgao,
      unidade: config.unidade,
      municipioUf: config.municipioUf,
      cnpj: config.cnpj,
    );
    final map = salvo.toMap();
    try {
      await db.insert(
        'instituicao_config',
        map,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } on DatabaseException catch (e) {
      throw DatabaseAppException(
        'Erro ao salvar dados institucionais.',
        cause: e,
      );
    }

    await _auditoriaRepository.registrar(
      tabela: 'instituicao_config',
      registroId: 1,
      acao: 'UPDATE',
      resumo:
          'Dados institucionais atualizados: ${salvo.unidade} '
          '(${salvo.municipioUf})',
    );

    return InstituicaoConfig.fromMap(map);
  }
}
