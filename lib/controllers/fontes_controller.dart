import 'package:signals_flutter/signals_flutter.dart';

import '../models/fonte_recurso.dart';
import '../repositories/fonte_repository.dart';

class FontesController {
  FontesController(this._repository);

  final FonteRepository _repository;

  final fontes = signal<List<FonteRecurso>>([]);
  final carregando = signal<bool>(false);
  final erro = signal<String?>(null);

  late final ativas = computed<List<FonteRecurso>>(
    () => fontes.value.where((f) => f.ativo).toList(),
  );

  Future<void> carregar() async {
    carregando.value = true;
    erro.value = null;
    try {
      fontes.value = await _repository.listar();
    } catch (e) {
      erro.value = e.toString();
    } finally {
      carregando.value = false;
    }
  }

  Future<String?> salvar(FonteRecurso fonte) async {
    erro.value = null;
    try {
      await _repository.salvar(fonte);
      await carregar();
      return null;
    } catch (e) {
      final msg = e.toString();
      erro.value = msg;
      return msg;
    }
  }

  Future<String?> excluir(FonteRecurso fonte) async {
    erro.value = null;
    try {
      await _repository.excluir(fonte);
      await carregar();
      return null;
    } catch (e) {
      final msg = e.toString();
      erro.value = msg;
      return msg;
    }
  }

  Future<String?> alternarAtiva(FonteRecurso fonte, bool ativo) async {
    erro.value = null;
    try {
      await _repository.alternarAtiva(fonte, ativo);
      await carregar();
      return null;
    } catch (e) {
      final msg = e.toString();
      erro.value = msg;
      return msg;
    }
  }
}

