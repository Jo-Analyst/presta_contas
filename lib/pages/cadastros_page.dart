import 'package:flutter/material.dart';
import 'package:presta_contas/core/theme/app_theme.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../controllers/fontes_controller.dart';
import '../controllers/lancamentos_controller.dart';
import '../controllers/setores_controller.dart';
import '../core/di/service_locator.dart';
import '../models/fonte_recurso.dart';
import '../models/setor.dart';
import '../widgets/adaptive_scrollbar.dart';

class CadastrosPage extends StatelessWidget {
  const CadastrosPage({super.key});

  @override
  Widget build(BuildContext cYontext) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: const [
          TabBar(
            tabs: [
              Tab(icon: Icon(Icons.account_tree_outlined), text: 'Setores'),
              Tab(
                icon: Icon(Icons.savings_outlined),
                text: 'Fontes de Recurso',
              ),
            ],
          ),
          Expanded(child: TabBarView(children: [_SetoresTab(), _FontesTab()])),
        ],
      ),
    );
  }
}

class _SetoresTab extends StatelessWidget {
  const _SetoresTab();

  Future<void> _abrirDialog(BuildContext context, [Setor? setor]) async {
    final nomeCtrl = TextEditingController(text: setor?.nome ?? '');
    final siglaCtrl = TextEditingController(text: setor?.sigla ?? '');
    final respCtrl = TextEditingController(text: setor?.responsavelNome ?? '');
    final cargoCtrl = TextEditingController(
      text: setor?.responsavelCargo ?? '',
    );
    final matCtrl = TextEditingController(
      text: setor?.responsavelMatricula ?? '',
    );
    final formKey = GlobalKey<FormState>();

    final ctrl = getIt<SetoresController>();
    final lancCtrl = getIt<LancamentosController>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(setor == null ? 'Novo Setor' : 'Editar Setor'),
        content: SizedBox(
          width: 460,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: siglaCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Sigla *',
                      hintText: 'Ex.: PAIF',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: nomeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nome do Setor *',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: respCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Responsável (para assinatura PDF) *',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: cargoCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Cargo do Responsável *',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: matCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Matrícula (opcional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final erro = await ctrl.salvar(
                Setor(
                  id: setor?.id,
                  nome: nomeCtrl.text.trim(),
                  sigla: siglaCtrl.text.trim().toUpperCase(),
                  responsavelNome: respCtrl.text.trim(),
                  responsavelCargo: cargoCtrl.text.trim(),
                  responsavelMatricula: matCtrl.text.trim(),
                  ativo: setor?.ativo ?? true,
                  criadoEm: setor?.criadoEm,
                ),
              );
              if (!ctx.mounted) return;
              if (erro != null) {
                ScaffoldMessenger.of(ctx)
                    .showSnackBar(SnackBar(content: Text(erro)));
                return;
              }
              await lancCtrl.carregar();
              if (ctx.mounted) Navigator.of(ctx).pop(true);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Setor salvo com sucesso.')));
    }
  }

  Future<void> _confirmarExclusao(BuildContext context, Setor setor) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir setor?'),
        content: Text(
          'Deseja excluir o setor "${setor.nome}" (${setor.sigla})?\n\n'
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final ctrl = getIt<SetoresController>();
    final erro = await ctrl.excluir(setor);
    if (!context.mounted) return;
    if (erro != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(erro)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Setor excluído com sucesso.')),
      );
      await getIt<LancamentosController>().carregar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = getIt<SetoresController>();
    final scrollCtrl = ScrollController();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo setor'),
      ),
      body: SignalBuilder(
        builder: (context) {
          final lista = ctrl.setores.value;
          return AdaptiveScrollbar(
            controller: scrollCtrl,
            child: ListView.separated(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: lista.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final s = lista[index];
                return Card(
                  child: ListTile(
                    leading: Chip(
                      label: Text(
                        s.sigla,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    title: Text(
                      s.nome,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Responsável: ${s.responsavelNome} (${s.responsavelCargo})'
                      '${s.responsavelMatricula != null ? " • Mat.: ${s.responsavelMatricula}" : ""}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: s.ativo,
                          onChanged: (v) async {
                            await ctrl.alternarAtivo(s, v);
                            await getIt<LancamentosController>().carregar();
                          },
                        ),
                        IconButton(
                          mouseCursor: SystemMouseCursors.click,
                          tooltip: 'Editar',
                          onPressed: () => _abrirDialog(context, s),
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: AppTheme.seedColor,
                          ),
                        ),
                        IconButton(
                          mouseCursor: SystemMouseCursors.click,
                          tooltip: 'Excluir',
                          onPressed: () => _confirmarExclusao(context, s),
                          icon: Icon(
                            Icons.delete_outline,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _FontesTab extends StatelessWidget {
  const _FontesTab();

  Future<void> _abrirDialog(BuildContext context, [FonteRecurso? fonte]) async {
    final codigoCtrl = TextEditingController(text: fonte?.codigo ?? '');
    final nomeCtrl = TextEditingController(text: fonte?.nome ?? '');
    final descCtrl = TextEditingController(text: fonte?.descricao ?? '');
    final formKey = GlobalKey<FormState>();

    final ctrl = getIt<FontesController>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          fonte == null ? 'Nova Fonte de Recurso' : 'Editar Fonte de Recurso',
        ),
        content: SizedBox(
          width: 460,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: codigoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Código *',
                    hintText: 'Ex.: FNAS-PBF',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: nomeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome da Fonte *',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Descrição (opcional)',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final erro = await ctrl.salvar(
                FonteRecurso(
                  id: fonte?.id,
                  codigo: codigoCtrl.text.trim().toUpperCase(),
                  nome: nomeCtrl.text.trim(),
                  descricao: descCtrl.text.trim(),
                  ativo: fonte?.ativo ?? true,
                  criadoEm: fonte?.criadoEm,
                ),
              );
              if (!ctx.mounted) return;
              if (erro != null) {
                ScaffoldMessenger.of(ctx)
                    .showSnackBar(SnackBar(content: Text(erro)));
                return;
              }
              Navigator.of(ctx).pop(true);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Fonte salva com sucesso.')));
    }
  }

  Future<void> _confirmarExclusao(BuildContext context, FonteRecurso fonte) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir fonte de recurso?'),
        content: Text(
          'Deseja excluir a fonte "${fonte.nome}" (${fonte.codigo})?\n\n'
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final ctrl = getIt<FontesController>();
    final erro = await ctrl.excluir(fonte);
    if (!context.mounted) return;
    if (erro != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(erro)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fonte excluída com sucesso.')),
      );
      await getIt<LancamentosController>().carregar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = getIt<FontesController>();
    final scrollCtrl = ScrollController();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nova fonte'),
      ),
      body: SignalBuilder(
        builder: (context) {
          final lista = ctrl.fontes.value;
          return AdaptiveScrollbar(
            controller: scrollCtrl,
            child: ListView.separated(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: lista.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final f = lista[index];
                return Card(
                  child: ListTile(
                    leading: Chip(
                      label: Text(
                        f.codigo,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    title: Text(
                      f.nome,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: f.descricao != null ? Text(f.descricao!) : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: f.ativo,
                          onChanged: (v) => ctrl.alternarAtiva(f, v),
                        ),
                        IconButton(
                          mouseCursor: SystemMouseCursors.click,
                          tooltip: 'Editar',
                          onPressed: () => _abrirDialog(context, f),
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: AppTheme.seedColor,
                          ),
                        ),
                        IconButton(
                          mouseCursor: SystemMouseCursors.click,
                          tooltip: 'Excluir',
                          onPressed: () => _confirmarExclusao(context, f),
                          icon: Icon(
                            Icons.delete_outline,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
