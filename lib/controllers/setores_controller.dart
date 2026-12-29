import 'package:signals_flutter/signals_flutter.dart';

import '../models/setor.dart';
import '../repositories/setor_repository.dart';

class SetoresController {
  SetoresController(this._repository);

  final SetorRepository _repository;

  final setores = signal<List<Setor>>([]);
  final carregando = signal<bool>(false);
  final erro = signal<String?>(null);

  late final ativos = computed<List<Setor>>(
    () => setores.value.where((s) => s.ativo).toList(),
  );

  Future<void> carregar() async {
    carregando.value = true;
    erro.value = null;
    try {
      setores.value = await _repository.listar();
    } catch (e) {
      erro.value = e.toString();
    } finally {
      carregando.value = false;
    }
  }

  Future<String?> salvar(Setor setor) async {
    erro.value = null;
    try {
      await _repository.salvar(setor);
      await carregar();
      return null;
    } catch (e) {
      final msg = e.toString();
      erro.value = msg;
      return msg;
    }
  }

  Future<String?> excluir(Setor setor) async {
    erro.value = null;
    try {
      await _repository.excluir(setor);
      await carregar();
      return null;
    } catch (e) {
      final msg = e.toString();
      erro.value = msg;
      return msg;
    }
  }

  Future<String?> alternarAtivo(Setor setor, bool ativo) async {
    erro.value = null;
    try {
      await _repository.alternarAtivo(setor, ativo);
      await carregar();
      return null;
    } catch (e) {
      final msg = e.toString();
      erro.value = msg;
      return msg;
    }
  }
}

