import 'package:get_it/get_it.dart';

import '../../controllers/backup_controller.dart';
import '../../controllers/fontes_controller.dart';
import '../../controllers/instituicao_controller.dart';
import '../../controllers/lancamentos_controller.dart';
import '../../controllers/relatorio_controller.dart';
import '../../controllers/setores_controller.dart';
import '../../controllers/theme_controller.dart';
import '../../repositories/auditoria_repository.dart';
import '../../repositories/comprovante_repository.dart';
import '../../repositories/fonte_repository.dart';
import '../../repositories/instituicao_repository.dart';
import '../../repositories/lancamento_repository.dart';
import '../../repositories/setor_repository.dart';
import '../../services/arquivo_comprovante_service.dart';
import '../../services/backup_service.dart';
import '../../services/relatorio_pdf_service.dart';
import '../config/app_config.dart';
import '../database/database_helper.dart';

final GetIt getIt = GetIt.instance;

/// Registra dependências no `get_it` (core, repositories, services e controllers).
Future<void> setupServiceLocator({AppConfig? configOverride}) async {
  if (getIt.isRegistered<AppConfig>()) {
    await getIt.reset();
  }

  DatabaseHelper.ensurePlatformFactoryInitialized();

  final config = configOverride ?? await AppConfig.load();
  getIt.registerSingleton<AppConfig>(config);

  // Core Database
  getIt.registerLazySingleton<DatabaseHelper>(
    () => DatabaseHelper(config: getIt<AppConfig>()),
  );

  // Repositories
  getIt.registerLazySingleton<AuditoriaRepository>(
    () => AuditoriaRepository(getIt<DatabaseHelper>()),
  );
  getIt.registerLazySingleton<SetorRepository>(
    () => SetorRepository(
      getIt<DatabaseHelper>(),
      getIt<AuditoriaRepository>(),
    ),
  );
  getIt.registerLazySingleton<FonteRepository>(
    () => FonteRepository(
      getIt<DatabaseHelper>(),
      getIt<AuditoriaRepository>(),
    ),
  );
  getIt.registerLazySingleton<ComprovanteRepository>(
    () => ComprovanteRepository(
      getIt<DatabaseHelper>(),
      getIt<AuditoriaRepository>(),
    ),
  );
  getIt.registerLazySingleton<InstituicaoRepository>(
    () => InstituicaoRepository(
      getIt<DatabaseHelper>(),
      getIt<AuditoriaRepository>(),
    ),
  );
  getIt.registerLazySingleton<LancamentoRepository>(
    () => LancamentoRepository(
      getIt<DatabaseHelper>(),
      getIt<SetorRepository>(),
      getIt<FonteRepository>(),
      getIt<ComprovanteRepository>(),
      getIt<AuditoriaRepository>(),
    ),
  );

  // Services
  getIt.registerLazySingleton<ArquivoComprovanteService>(
    () => ArquivoComprovanteService(),
  );
  getIt.registerLazySingleton<BackupService>(
    () => BackupService(getIt<DatabaseHelper>(), getIt<AppConfig>()),
  );
  getIt.registerLazySingleton<RelatorioPdfService>(
    () => RelatorioPdfService(getIt<InstituicaoController>()),
  );

  // Controllers (signals_flutter)
  getIt.registerLazySingleton<ThemeController>(
    () => ThemeController(getIt<DatabaseHelper>()),
  );
  getIt.registerLazySingleton<SetoresController>(
    () => SetoresController(getIt<SetorRepository>()),
  );
  getIt.registerLazySingleton<FontesController>(
    () => FontesController(getIt<FonteRepository>()),
  );
  getIt.registerLazySingleton<LancamentosController>(
    () => LancamentosController(
      getIt<LancamentoRepository>(),
      getIt<ComprovanteRepository>(),
      getIt<ArquivoComprovanteService>(),
    ),
  );
  getIt.registerLazySingleton<InstituicaoController>(
    () => InstituicaoController(getIt<InstituicaoRepository>()),
  );
  getIt.registerLazySingleton<RelatorioController>(
    () => RelatorioController(
      getIt<LancamentoRepository>(),
      getIt<RelatorioPdfService>(),
      getIt<InstituicaoController>(),
    ),
  );
  getIt.registerLazySingleton<BackupController>(
    () => BackupController(
      getIt<BackupService>(),
      getIt<AuditoriaRepository>(),
    ),
  );
}

