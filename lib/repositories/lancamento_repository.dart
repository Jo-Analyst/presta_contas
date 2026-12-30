import '../../core/database/database_helper.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/currency_utils_br.dart';
import '../../core/utils/date_utils_br.dart';
import '../../models/comprovante.dart';
import '../../models/lancamento.dart';
import '../../models/relatorio_dados.dart';
import '../../models/relatorio_filtro.dart';
import '../../models/setor.dart';
import '../../models/tipo_movimento.dart';
import 'auditoria_repository.dart';
import 'comprovante_repository.dart';
import 'fonte_repository.dart';
import 'setor_repository.dart';

class LancamentoRepository {
  LancamentoRepository(
    this._dbHelper,
    this._setorRepository,
    this._fonteRepository,
    this._comprovanteRepository,
    this._auditoriaRepository,
  );

  final DatabaseHelper _dbHelper;
  final SetorRepository _setorRepository;
  final FonteRepository _fonteRepository;
  final ComprovanteRepository _comprovanteRepository;
  final AuditoriaRepository _auditoriaRepository;

  Future<List<Lancamento>> listar({
    int? setorId,
    int? fonteId,
    TipoMovimento? tipo,
    String? dataInicioIso,
    String? dataFimIso,
    String? busca,
  }) async {
    final db = await _dbHelper.database;
    final whereClauses = <String>[];
    final args = <Object?>[];

    if (setorId != null) {
      whereClauses.add('l.setor_id = ?');
      args.add(setorId);
    }
    if (fonteId != null) {
      whereClauses.add('l.fonte_id = ?');
      args.add(fonteId);
    }
    if (tipo != null) {
      whereClauses.add('l.tipo = ?');
      args.add(tipo.codigo);
    }
    if (dataInicioIso != null && dataFimIso != null) {
      whereClauses.add('l.data_movimento BETWEEN ? AND ?');
      args.addAll([dataInicioIso, dataFimIso]);
    } else if (dataInicioIso != null) {
      whereClauses.add('l.data_movimento >= ?');
      args.add(dataInicioIso);
    } else if (dataFimIso != null) {
      whereClauses.add('l.data_movimento <= ?');
      args.add(dataFimIso);
    }
    if (busca != null && busca.trim().isNotEmpty) {
      final like = '%${busca.trim()}%';
      whereClauses.add(
        '(l.descricao LIKE ? OR l.favorecido LIKE ? OR l.numero_documento LIKE ? '
        'OR l.categoria LIKE ? OR s.nome LIKE ? OR s.sigla LIKE ? '
        'OR f.nome LIKE ? OR f.codigo LIKE ?)',
      );
      args.addAll([like, like, like, like, like, like, like, like]);
    }

    final whereSql = whereClauses.isEmpty
        ? ''
        : 'WHERE ${whereClauses.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT
        l.*,
        s.nome AS setor_nome,
        s.sigla AS setor_sigla,
        f.nome AS fonte_nome,
        f.codigo AS fonte_codigo,
        (SELECT COUNT(1) FROM comprovantes c WHERE c.lancamento_id = l.id) AS total_comprovantes
      FROM lancamentos l
      INNER JOIN setores s ON s.id = l.setor_id
      INNER JOIN fontes f ON f.id = l.fonte_id
      $whereSql
      ORDER BY l.data_movimento DESC, l.id DESC
    ''', args);

    return rows.map(Lancamento.fromMap).toList();
  }

  Future<int> salvar(Lancamento lancamento) async {
    _validarLancamento(lancamento);

    final db = await _dbHelper.database;

    // Saída exige saldo suficiente na fonte de recurso.
    if (lancamento.tipo == TipoMovimento.saida) {
      final saldo = await calcularSaldoFonte(
        lancamento.fonteId,
        setorId: lancamento.setorId,
        ignorarLancamentoId: lancamento.id,
      );
      if (saldo <= 0) {
        throw const ValidationException(
          'A fonte de recurso selecionada não possui saldo disponível para saídas.',
        );
      }
      if (lancamento.valorCentavos > saldo) {
        throw ValidationException(
          'Saldo insuficiente na fonte de recurso. '
          'Disponível: ${CurrencyUtilsBr.formatCentavos(saldo)}.',
        );
      }
    }

    if (lancamento.id == null) {
      final id = await db.insert('lancamentos', lancamento.toMap());
      await _auditoriaRepository.registrar(
        tabela: 'lancamentos',
        registroId: id,
        acao: 'INSERT',
        resumo:
            '${lancamento.tipo.label} de ${CurrencyUtilsBr.formatCentavos(lancamento.valorCentavos)} '
            'em ${lancamento.dataMovimentoBr} (${lancamento.descricao})',
      );
      return id;
    } else {
      await db.update(
        'lancamentos',
        lancamento.toMap(),
        where: 'id = ?',
        whereArgs: [lancamento.id],
      );
      await _auditoriaRepository.registrar(
        tabela: 'lancamentos',
        registroId: lancamento.id,
        acao: 'UPDATE',
        resumo:
            'Atualizado ${lancamento.tipo.label} de ${CurrencyUtilsBr.formatCentavos(lancamento.valorCentavos)} '
            'em ${lancamento.dataMovimentoBr} (${lancamento.descricao})',
      );
      return lancamento.id!;
    }
  }

  Future<void> excluir(Lancamento lancamento) async {
    if (lancamento.id == null) return;
    final db = await _dbHelper.database;
    await db.delete('lancamentos', where: 'id = ?', whereArgs: [lancamento.id]);
    await _auditoriaRepository.registrar(
      tabela: 'lancamentos',
      registroId: lancamento.id,
      acao: 'DELETE',
      resumo:
          'Excluído ${lancamento.tipo.label} de ${CurrencyUtilsBr.formatCentavos(lancamento.valorCentavos)} '
          'em ${lancamento.dataMovimentoBr} (${lancamento.descricao})',
    );
  }

  /// Saldo acumulado de uma fonte de recurso em centavos
  /// (`entradas - saidas`), opcionalmente restrito a um setor
  /// (`setor_id + fonte_id`) e excluindo um lançamento
  /// (útil na edição para ignorar o próprio registro).
  Future<int> calcularSaldoFonte(
    int fonteId, {
    int? setorId,
    int? ignorarLancamentoId,
  }) async {
    final db = await _dbHelper.database;
    final clauses = <String>['fonte_id = ?'];
    final args = <Object?>[fonteId];

    if (setorId != null) {
      clauses.add('setor_id = ?');
      args.add(setorId);
    }
    if (ignorarLancamentoId != null) {
      clauses.add('id != ?');
      args.add(ignorarLancamentoId);
    }

    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN tipo = 'entrada' THEN valor_centavos ELSE -valor_centavos END), 0) AS saldo
      FROM lancamentos
      WHERE ${clauses.join(' AND ')}
    ''', args);

    return (rows.first['saldo'] as num?)?.toInt() ?? 0;
  }

  /// Calcula saldo anterior (`data_movimento < dataInicioIso`) em centavos.
  Future<int> calcularSaldoAnterior({
    required String dataInicioIso,
    int? setorId,
    int? fonteId,
  }) async {
    final db = await _dbHelper.database;
    final clauses = <String>['data_movimento < ?'];
    final args = <Object?>[dataInicioIso];

    if (setorId != null) {
      clauses.add('setor_id = ?');
      args.add(setorId);
    }
    if (fonteId != null) {
      clauses.add('fonte_id = ?');
      args.add(fonteId);
    }

    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN tipo = 'entrada' THEN valor_centavos ELSE -valor_centavos END), 0) AS saldo
      FROM lancamentos
      WHERE ${clauses.join(' AND ')}
    ''', args);

    return (rows.first['saldo'] as num?)?.toInt() ?? 0;
  }

  /// Calcula resumo financeiro (saldo anterior, entradas, saídas, saldo final).
  /// Limites `null` significam "sem limite" (ex.: período "Tudo" do Dashboard);
  /// sem data inicial, o saldo anterior é zero por definição.
  Future<ResumoSaldo> calcularResumoPeriodo({
    String? dataInicioIso,
    String? dataFimIso,
    int? setorId,
    int? fonteId,
  }) async {
    final saldoAnterior = dataInicioIso == null
        ? 0
        : await calcularSaldoAnterior(
            dataInicioIso: dataInicioIso,
            setorId: setorId,
            fonteId: fonteId,
          );

    final db = await _dbHelper.database;
    final clauses = <String>[];
    final args = <Object?>[];

    if (dataInicioIso != null && dataFimIso != null) {
      clauses.add('data_movimento BETWEEN ? AND ?');
      args.addAll([dataInicioIso, dataFimIso]);
    } else if (dataInicioIso != null) {
      clauses.add('data_movimento >= ?');
      args.add(dataInicioIso);
    } else if (dataFimIso != null) {
      clauses.add('data_movimento <= ?');
      args.add(dataFimIso);
    }

    if (setorId != null) {
      clauses.add('setor_id = ?');
      args.add(setorId);
    }
    if (fonteId != null) {
      clauses.add('fonte_id = ?');
      args.add(fonteId);
    }

    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN tipo = 'entrada' THEN valor_centavos ELSE 0 END), 0) AS entradas,
        COALESCE(SUM(CASE WHEN tipo = 'saida' THEN valor_centavos ELSE 0 END), 0) AS saidas
      FROM lancamentos
      ${clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}'}
    ''', args);

    return ResumoSaldo(
      saldoAnteriorCentavos: saldoAnterior,
      totalEntradasCentavos: (rows.first['entradas'] as num?)?.toInt() ?? 0,
      totalSaidasCentavos: (rows.first['saidas'] as num?)?.toInt() ?? 0,
    );
  }

  /// Consolida todos os dados necessários para o relatório PDF (individual ou geral).
  Future<RelatorioDados> montarDadosRelatorio(RelatorioFiltro filtro) async {
    filtro.validar();

    final inicioIso = filtro.dataInicioIso;
    final fimIso = filtro.dataFimIso;

    final setorSelecionado = filtro.setorId == null
        ? null
        : await _setorRepository.buscarPorId(filtro.setorId!);
    final fonteSelecionada = filtro.fonteId == null
        ? null
        : await _fonteRepository.buscarPorId(filtro.fonteId!);

    final lancamentos = await listar(
      setorId: filtro.setorId,
      fonteId: filtro.fonteId,
      dataInicioIso: inicioIso,
      dataFimIso: fimIso,
    );

    // Ordenação cronológica crescente para demonstração contábil e saldo acumulado.
    lancamentos.sort((a, b) {
      final cmpDate = a.dataMovimentoIso.compareTo(b.dataMovimentoIso);
      if (cmpDate != 0) return cmpDate;
      return (a.id ?? 0).compareTo(b.id ?? 0);
    });

    final setoresParaAgrupar = <Setor>[];
    if (setorSelecionado != null) {
      setoresParaAgrupar.add(setorSelecionado);
    } else {
      final todosSetores = await _setorRepository.listar();
      final idsComMovimento = lancamentos.map((l) => l.setorId).toSet();
      for (final s in todosSetores) {
        if (s.id != null && idsComMovimento.contains(s.id)) {
          setoresParaAgrupar.add(s);
        }
      }
    }

    final grupos = <GrupoSetorRelatorio>[];
    for (final setor in setoresParaAgrupar) {
      final itensDoSetor = lancamentos
          .where((l) => l.setorId == setor.id)
          .toList();
      if (itensDoSetor.isEmpty) continue;

      final resumoSetor = await calcularResumoPeriodo(
        dataInicioIso: inicioIso,
        dataFimIso: fimIso,
        setorId: setor.id,
        fonteId: filtro.fonteId,
      );

      grupos.add(
        GrupoSetorRelatorio(
          setor: setor,
          resumo: resumoSetor,
          lancamentos: itensDoSetor,
        ),
      );
    }

    final resumoGeral = await calcularResumoPeriodo(
      dataInicioIso: inicioIso,
      dataFimIso: fimIso,
      setorId: filtro.setorId,
      fonteId: filtro.fonteId,
    );

    final comprovantesPorLancamento = filtro.incluirComprovantes
        ? await _comprovanteRepository.listarPorLancamentos(
            lancamentos.where((l) => l.id != null).map((l) => l.id!).toList(),
          )
        : <int, List<Comprovante>>{};

    return RelatorioDados(
      filtro: filtro,
      setorSelecionado: setorSelecionado,
      fonteSelecionada: fonteSelecionada,
      grupos: grupos,
      resumoGeral: resumoGeral,
      comprovantesPorLancamento: comprovantesPorLancamento,
      geradoEm: DateTime.now(),
    );
  }

  /// Retorna resumo consolidado por setor (para Dashboard).
  /// Limites `null` significam "sem limite" (período "Tudo").
  Future<List<GrupoSetorRelatorio>> resumoPorSetor({
    String? dataInicioIso,
    String? dataFimIso,
    int? fonteId,
  }) async {
    final setores = await _setorRepository.listar(apenasAtivos: true);
    final resultado = <GrupoSetorRelatorio>[];
    for (final setor in setores) {
      if (setor.id == null) continue;
      final resumo = await calcularResumoPeriodo(
        dataInicioIso: dataInicioIso,
        dataFimIso: dataFimIso,
        setorId: setor.id,
        fonteId: fonteId,
      );
      resultado.add(
        GrupoSetorRelatorio(
          setor: setor,
          resumo: resumo,
          lancamentos: const [],
        ),
      );
    }
    return resultado;
  }

  void _validarLancamento(Lancamento lancamento) {
    if (lancamento.setorId <= 0) {
      throw const ValidationException(
        'Todo lançamento deve pertencer obrigatoriamente a um setor.',
      );
    }
    if (lancamento.fonteId <= 0) {
      throw const ValidationException('Selecione uma fonte de recurso válida.');
    }
    if (lancamento.valorCentavos <= 0) {
      throw const ValidationException(
        'O valor do lançamento deve ser maior que zero.',
      );
    }
    if (lancamento.descricao.trim().isEmpty) {
      throw const ValidationException(
        'Informe uma descrição para o lançamento.',
      );
    }
    // Valida formato ISO yyyy-MM-DD antes de persistir no SQLite.
    DateUtilsBr.parseIso(lancamento.dataMovimentoIso);
  }
}
