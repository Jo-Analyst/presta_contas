import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:presta_contas/controllers/instituicao_controller.dart';
import 'package:presta_contas/core/config/app_config.dart';
import 'package:presta_contas/core/database/database_helper.dart';
import 'package:presta_contas/core/database/database_migrations.dart';
import 'package:presta_contas/core/errors/app_exception.dart';
import 'package:presta_contas/models/instituicao_config.dart';
import 'package:presta_contas/models/lancamento.dart';
import 'package:presta_contas/models/relatorio_filtro.dart';
import 'package:presta_contas/models/tipo_movimento.dart';
import 'package:presta_contas/models/tipo_periodo.dart';
import 'package:presta_contas/repositories/auditoria_repository.dart';
import 'package:presta_contas/repositories/comprovante_repository.dart';
import 'package:presta_contas/repositories/fonte_repository.dart';
import 'package:presta_contas/repositories/instituicao_repository.dart';
import 'package:presta_contas/repositories/lancamento_repository.dart';
import 'package:presta_contas/repositories/setor_repository.dart';
import 'package:presta_contas/services/relatorio_pdf_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late String dbPath;
  late DatabaseHelper dbHelper;
  late LancamentoRepository lancRepo;
  late RelatorioPdfService pdfService;
  late int setorPaifId;
  late int setorScfvId;
  late int fonteFnasId;

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('presta_contas_test_');
    dbPath = p.join(tempDir.path, 'teste.db');

    // Simula banco v1 legado com dados pré-existentes antes da migração v2.
    final v1Db = await openDatabase(
      dbPath,
      version: 1,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await DatabaseMigrations.createV1Schema(db);
        final now = DateTime.now().toIso8601String();
        setorPaifId = await db.insert('setores', {
          'nome': 'PAIF Teste',
          'sigla': 'PAIF',
          'responsavel_nome': 'Maria Silva',
          'responsavel_cargo': 'Assistente Social',
          'ativo': 1,
          'criado_em': now,
        });
        setorScfvId = await db.insert('setores', {
          'nome': 'SCFV Teste',
          'sigla': 'SCFV',
          'responsavel_nome': 'João Souza',
          'responsavel_cargo': 'Orientador Social',
          'ativo': 1,
          'criado_em': now,
        });
        fonteFnasId = await db.insert('fontes', {
          'nome': 'FNAS Piso Básico',
          'codigo': 'FNAS-PBF',
          'ativo': 1,
          'criado_em': now,
        });
        // Saldo anterior (novembro/2026)
        await db.insert('lancamentos', {
          'setor_id': setorPaifId,
          'fonte_id': fonteFnasId,
          'data_movimento': '2026-11-15',
          'tipo': 'entrada',
          'valor_centavos': 100000, // R$ 1.000,00
          'descricao': 'Repasse anterior PAIF',
          'criado_em': now,
          'atualizado_em': now,
        });
      },
    );
    await v1Db.close();

    // Abre via DatabaseHelper (deve migrar v1 -> v2 sem perda de dados).
    final config = AppConfig.defaults();
    dbHelper = DatabaseHelper(config: config, customDatabasePath: dbPath);
    final auditoriaRepo = AuditoriaRepository(dbHelper);
    final setorRepo = SetorRepository(dbHelper, auditoriaRepo);
    final fonteRepo = FonteRepository(dbHelper, auditoriaRepo);
    final compRepo = ComprovanteRepository(dbHelper, auditoriaRepo);
    lancRepo = LancamentoRepository(
      dbHelper,
      setorRepo,
      fonteRepo,
      compRepo,
      auditoriaRepo,
    );
    final instituicaoCtrl = InstituicaoController(
      InstituicaoRepository(dbHelper, auditoriaRepo),
    );
    instituicaoCtrl.config.value = const InstituicaoConfig(
      orgao: 'Prefeitura Municipal Felício dos Santos',
      unidade: 'Secretaria Municipal de Promoção Social',
      municipioUf: 'Felício dos Santos-MG',
      cnpj: '17.754.201/0001-87',
    );
    pdfService = RelatorioPdfService(instituicaoCtrl);
  });

  tearDown(() async {
    await dbHelper.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('migração v1 -> v2 preserva dados e cria novas tabelas/colunas',
      () async {
    final db = await dbHelper.database;
    final lancsV1 = await db.query('lancamentos');
    expect(lancsV1.length, 1);
    expect(lancsV1.first['descricao'], 'Repasse anterior PAIF');

    final tabelas = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name IN ('comprovantes', 'auditoria_logs')",
    );
    expect(tabelas.length, 2);

    final setorCols = await db.rawQuery('PRAGMA table_info(setores)');
    expect(
      setorCols.any((c) => c['name'] == 'responsavel_matricula'),
      isTrue,
    );
  });

  test('saída exige saldo no par setor+fonte', () async {
    // O setUp já grava uma entrada de R$ 1.000,00 em PAIF/FNAS-PBF
    // (2026-11-15). SCFV/FNAS-PBF não possui saldo próprio.

    // Saída no SCFV com a mesma fonte deve ser bloqueada (saldo zero).
    await expectLater(
      lancRepo.salvar(
        Lancamento(
          setorId: setorScfvId,
          fonteId: fonteFnasId,
          dataMovimentoIso: '2026-12-01',
          tipo: TipoMovimento.saida,
          valorCentavos: 1000,
          descricao: 'Saída SCFV sem saldo próprio',
        ),
      ),
      throwsA(isA<ValidationException>()),
    );

    // Saída no PAIF acima do saldo (R$ 1.000,00) deve ser bloqueada.
    await expectLater(
      lancRepo.salvar(
        Lancamento(
          setorId: setorPaifId,
          fonteId: fonteFnasId,
          dataMovimentoIso: '2026-12-01',
          tipo: TipoMovimento.saida,
          valorCentavos: 150000,
          descricao: 'Saída PAIF acima do saldo',
        ),
      ),
      throwsA(isA<ValidationException>()),
    );

    // Saída válida no PAIF (R$ 400,00) é aceita.
    final id = await lancRepo.salvar(
      Lancamento(
        setorId: setorPaifId,
        fonteId: fonteFnasId,
        dataMovimentoIso: '2026-12-02',
        tipo: TipoMovimento.saida,
        valorCentavos: 40000,
        descricao: 'Saída PAIF dentro do saldo',
      ),
    );
    expect(id, isNotNull);

    // Saldo restante do par PAIF/FNAS é R$ 600,00: R$ 700,00 deve falhar.
    await expectLater(
      lancRepo.salvar(
        Lancamento(
          setorId: setorPaifId,
          fonteId: fonteFnasId,
          dataMovimentoIso: '2026-12-03',
          tipo: TipoMovimento.saida,
          valorCentavos: 70000,
          descricao: 'Saída PAIF estourando saldo restante',
        ),
      ),
      throwsA(isA<ValidationException>()),
    );

    // Edição: reduzir a saída para R$ 100,00 deve ser permitida
    // (o próprio lançamento é ignorado no cálculo do saldo).
    final lancamentoEditado = Lancamento(
      id: id,
      setorId: setorPaifId,
      fonteId: fonteFnasId,
      dataMovimentoIso: '2026-12-02',
      tipo: TipoMovimento.saida,
      valorCentavos: 10000,
      descricao: 'Saída PAIF dentro do saldo',
    );
    await lancRepo.salvar(lancamentoEditado);

    // Confirmar saldo restante: 100000 - 10000 = 90000.
    final saldo = await lancRepo.calcularSaldoFonte(
      fonteFnasId,
      setorId: setorPaifId,
    );
    expect(saldo, 90000);
  });

  test('calcula saldo anterior, subtotais por setor e bloqueia relatório vazio',
      () async {
    await lancRepo.salvar(
      Lancamento(
        setorId: setorPaifId,
        fonteId: fonteFnasId,
        dataMovimentoIso: '2026-12-05',
        tipo: TipoMovimento.saida,
        valorCentavos: 25050, // R$ 250,50
        descricao: 'Material de atendimento PAIF',
      ),
    );
    await lancRepo.salvar(
      Lancamento(
        setorId: setorScfvId,
        fonteId: fonteFnasId,
        dataMovimentoIso: '2026-12-10',
        tipo: TipoMovimento.entrada,
        valorCentavos: 50000, // R$ 500,00
        descricao: 'Repasse oficina SCFV',
      ),
    );

    // Consolidado dezembro/2026
    const filtroConsolidado = RelatorioFiltro(
      tipoPeriodo: TipoPeriodo.mesAno,
      ano: 2026,
      mes: 12,
    );
    final dados = await lancRepo.montarDadosRelatorio(filtroConsolidado);
    expect(dados.grupos.length, 2);
    expect(dados.resumoGeral.saldoAnteriorCentavos, 100000);
    expect(dados.resumoGeral.totalEntradasCentavos, 50000);
    expect(dados.resumoGeral.totalSaidasCentavos, 25050);
    expect(dados.resumoGeral.saldoFinalCentavos, 124950);

    // Gera PDF consolidado e verifica assinatura %PDF
    final pdfBytes = await pdfService.gerarPdf(dados);
    expect(pdfBytes.length, greaterThan(500));
    expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

    final nomeArquivo = pdfService.gerarNomeArquivo(dados);
    expect(nomeArquivo.contains('/'), isFalse);
    expect(nomeArquivo, contains('01-12-2026_a_31-12-2026'));

    // Período vazio deve lançar EmptyReportException
    const filtroVazio = RelatorioFiltro(
      tipoPeriodo: TipoPeriodo.mesAno,
      ano: 2025,
      mes: 1,
    );
    final dadosVazios = await lancRepo.montarDadosRelatorio(filtroVazio);
    expect(dadosVazios.isVazio, isTrue);
    expect(
      () => pdfService.gerarPdf(dadosVazios),
      throwsA(isA<EmptyReportException>()),
    );
  });
}
