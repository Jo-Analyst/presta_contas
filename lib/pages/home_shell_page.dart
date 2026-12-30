import 'package:flutter/material.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../controllers/backup_controller.dart';
import '../controllers/fontes_controller.dart';
import '../controllers/instituicao_controller.dart';
import '../controllers/lancamentos_controller.dart';
import '../controllers/relatorio_controller.dart';
import '../controllers/setores_controller.dart';
import '../core/di/service_locator.dart';
import '../core/utils/platform_utils.dart';
import 'cadastros_page.dart';
import 'configuracoes_page.dart';
import 'dashboard_page.dart';
import 'lancamentos_page.dart';
import 'relatorios_page.dart';

class HomeShellPage extends StatefulWidget {
  const HomeShellPage({super.key});

  @override
  State<HomeShellPage> createState() => _HomeShellPageState();
}

class _HomeShellPageState extends State<HomeShellPage> {
  int _selectedIndex = 0;

  late final InstituicaoController _instituicaoCtrl;
  late final SetoresController _setoresCtrl;
  late final FontesController _fontesCtrl;
  late final LancamentosController _lancamentosCtrl;
  late final RelatorioController _relatorioCtrl;
  late final BackupController _backupCtrl;

  static const _destinos = <_DestinoNav>[
    _DestinoNav(
      label: 'Painel',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
    ),
    _DestinoNav(
      label: 'Lançamentos',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
    ),
    _DestinoNav(
      label: 'Relatórios',
      icon: Icons.picture_as_pdf_outlined,
      selectedIcon: Icons.picture_as_pdf_rounded,
    ),
    _DestinoNav(
      label: 'Cadastros',
      icon: Icons.account_tree_outlined,
      selectedIcon: Icons.account_tree_rounded,
    ),
    _DestinoNav(
      label: 'Sistema',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _instituicaoCtrl = getIt<InstituicaoController>();
    _setoresCtrl = getIt<SetoresController>();
    _fontesCtrl = getIt<FontesController>();
    _lancamentosCtrl = getIt<LancamentosController>();
    _relatorioCtrl = getIt<RelatorioController>();
    _backupCtrl = getIt<BackupController>();
    _carregarInicial();
  }

  Future<void> _carregarInicial() async {
    await Future.wait([
      _instituicaoCtrl.carregar(),
      _setoresCtrl.carregar(),
      _fontesCtrl.carregar(),
      _lancamentosCtrl.carregar(),
      _lancamentosCtrl.carregarDashboard(),
      _backupCtrl.carregar(),
    ]);
    await _relatorioCtrl.atualizarPrevia();
  }

  Future<void> _recarregarTudo() async {
    await _carregarInicial();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardPage(
        onIrParaLancamentos: () => setState(() => _selectedIndex = 1),
        onIrParaRelatorios: (setorId) {
          _relatorioCtrl.atualizarFiltro(
            _relatorioCtrl.filtro.value.copyWith(
              setorId: setorId,
              limparSetor: setorId == null,
            ),
          );
          _relatorioCtrl.atualizarPrevia();
          setState(() => _selectedIndex = 2);
        },
      ),
      const LancamentosPage(),
      const RelatoriosPage(),
      const CadastrosPage(),
      ConfiguracoesPage(onBancoRestaurado: _recarregarTudo),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final useDesktop = PlatformUtils.useDesktopLayout(constraints.maxWidth);
        if (useDesktop) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (index) =>
                      setState(() => _selectedIndex = index),
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      children: [
                        // Icon(
                        //   Icons.account_balance_rounded,
                        //   size: 30,
                        //   color: Theme.of(context).colorScheme.primary,
                        // ),
                        Image.asset(
                          'assets/images/icon_logo.png',
                          width: 50,
                          height: 50,
                        ),
                        Text(
                          'PrestaContas',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                        ),
                      ],
                    ),
                  ),
                  destinations: _destinos
                      .map(
                        (d) => NavigationRailDestination(
                          icon: Icon(d.icon),
                          selectedIcon: Icon(d.selectedIcon),
                          label: Text(d.label),
                        ),
                      )
                      .toList(),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: Column(
                    children: [
                      _DesktopTopBar(
                        titulo: _destinos[_selectedIndex].label,
                        onRefresh: _recarregarTudo,
                      ),
                      const Divider(height: 1),
                      Expanded(child: pages[_selectedIndex]),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_destinos[_selectedIndex].label),
                _UnidadeLabel(
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Atualizar dados',
                onPressed: _recarregarTudo,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: pages[_selectedIndex],
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
            destinations: _destinos
                .map(
                  (d) => NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
                )
                .toList(),
          ),
        );
      },
    );
  }
}

class _DestinoNav {
  const _DestinoNav({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Exibe a unidade institucional cadastrada no SQLite de forma reativa.
class _UnidadeLabel extends StatelessWidget {
  const _UnidadeLabel({this.style, this.ellipsis = false});

  final TextStyle? style;
  final bool ellipsis;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final unidade =
            getIt<InstituicaoController>().config.value?.unidade ?? '';
        return Text(
          unidade.isEmpty ? 'PrestaContas' : unidade,
          overflow: ellipsis ? TextOverflow.ellipsis : null,
          style: style,
        );
      },
    );
  }
}

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({
    required this.titulo,
    required this.onRefresh,
  });

  final String titulo;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 58,
      color: scheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Text(
            titulo,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 12),
          Container(width: 1, height: 22, color: scheme.outlineVariant),
          const SizedBox(width: 12),
          Expanded(
            child: _UnidadeLabel(
              ellipsis: true,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          FilledButton.tonalIcon(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Atualizar'),
          ),
        ],
      ),
    );
  }
}
