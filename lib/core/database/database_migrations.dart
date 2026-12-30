import 'package:sqflite/sqflite.dart';

/// Migrações versionadas do banco SQLite com preservação integral de dados.
class DatabaseMigrations {
  DatabaseMigrations._();

  static const int currentVersion = 4;

  /// Cria o schema inicial v1 (setores, fontes, lancamentos).
  static Future<void> createV1Schema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS setores (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL UNIQUE,
        sigla TEXT NOT NULL UNIQUE,
        responsavel_nome TEXT NOT NULL,
        responsavel_cargo TEXT NOT NULL,
        ativo INTEGER NOT NULL DEFAULT 1,
        criado_em TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS fontes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL UNIQUE,
        codigo TEXT NOT NULL UNIQUE,
        descricao TEXT,
        ativo INTEGER NOT NULL DEFAULT 1,
        criado_em TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS lancamentos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        setor_id INTEGER NOT NULL,
        fonte_id INTEGER NOT NULL,
        data_movimento TEXT NOT NULL,
        tipo TEXT NOT NULL CHECK (tipo IN ('entrada', 'saida')),
        valor_centavos INTEGER NOT NULL CHECK (valor_centavos > 0),
        descricao TEXT NOT NULL,
        numero_documento TEXT,
        favorecido TEXT,
        criado_em TEXT NOT NULL,
        atualizado_em TEXT NOT NULL,
        FOREIGN KEY (setor_id) REFERENCES setores (id) ON DELETE RESTRICT,
        FOREIGN KEY (fonte_id) REFERENCES fontes (id) ON DELETE RESTRICT
      )
    ''');
  }

  /// Migração não destrutiva v1 -> v2:
  /// - Adiciona matrícula ao responsável do setor (`setores.responsavel_matricula`)
  /// - Adiciona `categoria` e `observacao` em `lancamentos`
  /// - Cria tabela `comprovantes` (anexos imagem/PDF com SHA-256)
  /// - Cria tabela `auditoria_logs` (trilha de auditoria)
  /// - Cria índices para queries filtradas por setor, fonte e período ISO
  static Future<void> upgradeV1ToV2(Database db) async {
    await _addColumnIfMissing(
      db,
      table: 'setores',
      column: 'responsavel_matricula',
      definition: 'TEXT',
    );
    await _addColumnIfMissing(
      db,
      table: 'lancamentos',
      column: 'categoria',
      definition: 'TEXT',
    );
    await _addColumnIfMissing(
      db,
      table: 'lancamentos',
      column: 'observacao',
      definition: 'TEXT',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS comprovantes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        lancamento_id INTEGER NOT NULL,
        nome_original TEXT NOT NULL,
        caminho_arquivo TEXT NOT NULL,
        tipo_arquivo TEXT NOT NULL CHECK (tipo_arquivo IN ('imagem', 'pdf')),
        sha256 TEXT NOT NULL,
        tamanho_bytes INTEGER NOT NULL CHECK (tamanho_bytes >= 0),
        criado_em TEXT NOT NULL,
        FOREIGN KEY (lancamento_id) REFERENCES lancamentos (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS auditoria_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tabela TEXT NOT NULL,
        registro_id INTEGER,
        acao TEXT NOT NULL,
        resumo TEXT NOT NULL,
        criado_em TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_lancamentos_setor_data '
      'ON lancamentos (setor_id, data_movimento)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_lancamentos_fonte_data '
      'ON lancamentos (fonte_id, data_movimento)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_lancamentos_data '
      'ON lancamentos (data_movimento)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_comprovantes_lancamento '
      'ON comprovantes (lancamento_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_auditoria_criado_em '
      'ON auditoria_logs (criado_em DESC)',
    );
  }

  /// Migração não destrutiva v2 -> v3:
  /// - Cria tabela `configuracoes` (chave/valor) para preferências locais
  ///   como o tema do aplicativo.
  static Future<void> upgradeV2ToV3(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS configuracoes (
        chave TEXT PRIMARY KEY,
        valor TEXT NOT NULL
      )
    ''');
  }

  /// Migração não destrutiva v3 -> v4:
  /// - Cria tabela `instituicao_config` (linha única `id = 1`) com os dados
  ///   institucionais antes lidos do `.env` (órgão, unidade, município/UF, CNPJ).
  static const String createInstituicaoConfigTable = '''
    CREATE TABLE IF NOT EXISTS instituicao_config (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      orgao TEXT NOT NULL DEFAULT '',
      unidade TEXT NOT NULL DEFAULT '',
      municipio_uf TEXT NOT NULL DEFAULT '',
      cnpj TEXT NOT NULL DEFAULT '',
      atualizado_em TEXT NOT NULL
    )
  ''';

  static Future<void> upgradeV3ToV4(Database db) async {
    await db.execute(createInstituicaoConfigTable);
  }

  /// Executa todas as migrações pendentes sem perda de dados.
  static Future<void> runMigrations(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2 && newVersion >= 2) {
      await upgradeV1ToV2(db);
    }
    if (oldVersion < 3 && newVersion >= 3) {
      await upgradeV2ToV3(db);
    }
    if (oldVersion < 4 && newVersion >= 4) {
      await upgradeV3ToV4(db);
    }
  }

  /// Seed inicial apenas em criação limpa (`onCreate`).
  static Future<void> seedInitialData(Database db) async {
    final nowIso = DateTime.now().toIso8601String();

    final setoresIniciais = <Map<String, Object?>>[
      {
        'nome': 'Administração e Coordenação',
        'sigla': 'ADM',
        'responsavel_nome': '',
        'responsavel_cargo': '',
        'responsavel_matricula': null,
        'ativo': 1,
        'criado_em': nowIso,
      },
      {
        'nome': 'PAIF - Atendimento Integral à Família',
        'sigla': 'PAIF',
        'responsavel_nome': 'Técnico(a) de Referência PAIF',
        'responsavel_cargo': 'Assistente Social / Psicólogo(a)',
        'responsavel_matricula': null,
        'ativo': 1,
        'criado_em': nowIso,
      },
      {
        'nome': 'SCFV - Convivência e Fortalecimento de Vínculos',
        'sigla': 'SCFV',
        'responsavel_nome': 'Orientador(a) Social SCFV',
        'responsavel_cargo': 'Coordenador(a) SCFV',
        'responsavel_matricula': null,
        'ativo': 1,
        'criado_em': nowIso,
      },
      {
        'nome': 'Cadastro Único / Bolsa Família',
        'sigla': 'CADUN',
        'responsavel_nome': 'Responsável CadÚnico',
        'responsavel_cargo': 'Entrevistador(a) Social',
        'responsavel_matricula': null,
        'ativo': 1,
        'criado_em': nowIso,
      },
      {
        'nome': 'Benefícios Eventuais',
        'sigla': 'BENEV',
        'responsavel_nome': 'Responsável Benefícios Eventuais',
        'responsavel_cargo': 'Assistente Social',
        'responsavel_matricula': null,
        'ativo': 1,
        'criado_em': nowIso,
      },
    ];

    for (final setor in setoresIniciais) {
      await db.insert(
        'setores',
        setor,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    final fontesIniciais = <Map<String, Object?>>[
      {
        'nome': 'Fundo Nacional de Assistência Social (Piso Básico Fixo)',
        'codigo': 'FNAS-PBF',
        'descricao': 'Repasse federal destinado ao custeio do PAIF/SCFV.',
        'ativo': 1,
        'criado_em': nowIso,
      },
      {
        'nome': 'Fundo Estadual de Assistência Social',
        'codigo': 'FEAS',
        'descricao': 'Cofinanciamento estadual para ações socioassistenciais.',
        'ativo': 1,
        'criado_em': nowIso,
      },
      {
        'nome': 'Recursos Próprios Municipais',
        'codigo': 'FMAS-MUN',
        'descricao': 'Dotação orçamentária municipal vinculada ao FMAS.',
        'ativo': 1,
        'criado_em': nowIso,
      },
      {
        'nome': 'IGD-PBF (Índice de Gestão Descentralizada)',
        'codigo': 'IGD-PBF',
        'descricao': 'Apoio à gestão do Cadastro Único e Programa Bolsa Família.',
        'ativo': 1,
        'criado_em': nowIso,
      },
    ];

    for (final fonte in fontesIniciais) {
      await db.insert(
        'fontes',
        fonte,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  static Future<void> _addColumnIfMissing(
    Database db, {
    required String table,
    required String column,
    required String definition,
  }) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }
}

