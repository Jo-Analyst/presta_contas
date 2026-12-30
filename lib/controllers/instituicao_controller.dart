import 'package:signals_flutter/signals_flutter.dart';

import '../core/errors/app_exception.dart';
import '../models/instituicao_config.dart';
import '../repositories/instituicao_repository.dart';

/// Controla os dados institucionais (órgão, unidade, município/UF e CNPJ)
/// carregados do SQLite e usados no cabeçalho dos relatórios PDF.
class InstituicaoController {
  InstituicaoController(this._repository);

  final InstituicaoRepository _repository;

  final config = signal<InstituicaoConfig?>(null);
  final carregando = signal<bool>(false);
  final erro = signal<String?>(null);
  final mensagemSucesso = signal<String?>(null);

  /// Carrega a configuração persistida. Sem registro, mantém `null`.
  Future<void> carregar() async {
    carregando.value = true;
    erro.value = null;
    try {
      config.value = await _repository.buscar();
    } catch (e) {
      erro.value = e.toString();
    } finally {
      carregando.value = false;
    }
  }

  /// Valida e persiste a configuração, atualizando o signal reativamente.
  Future<bool> salvar(InstituicaoConfig novaConfig) async {
    carregando.value = true;
    erro.value = null;
    mensagemSucesso.value = null;
    try {
      final salvo = await _repository.salvar(novaConfig);
      config.value = salvo;
      mensagemSucesso.value = 'Dados institucionais salvos com sucesso.';
      return true;
    } catch (e) {
      erro.value = e is AppException ? e.message : e.toString();
      return false;
    } finally {
      carregando.value = false;
    }
  }
}
