import 'package:flutter/material.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';

import '../controllers/instituicao_controller.dart';
import '../controllers/lancamentos_controller.dart';
import '../controllers/theme_controller.dart';
import '../core/di/service_locator.dart';
import 'home_shell_page.dart';

/// Splash de inicialização do PrestaContas.
///
/// Exibe logo com animação de fade/scale, título, indicador de
/// carregamento e rodapé do desenvolvedor. Enquanto isso executa o
/// carregamento de tema, dados institucionais e dashboard; ao concluir,
/// transiciona para a [HomeShellPage]. Em caso de erro, oferece retry.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  bool _pronto = false;
  bool _carregando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    final curved = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.easeOutCubic,
    );
    _fade = Tween<double>(begin: 0, end: 1).animate(curved);
    _scale = Tween<double>(begin: 0.85, end: 1).animate(curved);
    _animCtrl.forward();
    _inicializar();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _inicializar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final themeCtrl = getIt<ThemeController>();
      final instituicaoCtrl = getIt<InstituicaoController>();
      final lancamentosCtrl = getIt<LancamentosController>();

      await themeCtrl.carregar();
      await instituicaoCtrl.carregar();
      await Future.wait([
        lancamentosCtrl.carregar(),
        lancamentosCtrl.carregarDashboard(),
      ]);

      // Os controllers registram falhas em signals em vez de propagar;
      // tratamos como erro de inicialização para permitir retry.
      final falha = instituicaoCtrl.erro.value ?? lancamentosCtrl.erro.value;
      if (falha != null) {
        throw StateError(falha);
      }

      // Mantém o splash visível tempo suficiente para a animação.
      await Future.delayed(const Duration(milliseconds: 5000));
      if (mounted) setState(() => _pronto = true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget destino;
    final Key chave;
    if (_erro != null) {
      destino = _buildErro(context);
      chave = const ValueKey('erro');
    } else if (_pronto) {
      destino = const HomeShellPage();
      chave = const ValueKey('home');
    } else {
      destino = _buildCarregando(context);
      chave = const ValueKey('splash');
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      child: KeyedSubtree(key: chave, child: destino),
    );
  }

  Widget _buildCarregando(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: FadeTransition(
                  opacity: _fade,
                  child: ScaleTransition(
                    scale: _scale,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/images/icon_logo_desc.png',
                          width: 250,
                          height: 250,
                        ),
                        // const SizedBox(height: 20),
                        // Text(
                        //   'PrestaContas',
                        //   style: Theme.of(context)
                        //       .textTheme
                        //       .headlineMedium
                        //       ?.copyWith(
                        //         fontWeight: FontWeight.w800,
                        //         color: scheme.primary,
                        //       ),
                        // ),
                        // const SizedBox(height: 6),
                        Text(
                          'Prestação de Contas por Setor',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        // const SizedBox(height: 28),
                        if (_carregando) ...[
                          LoadingAnimationWidget.newtonCradle(
                            color: scheme.primary,
                            size: 80,
                          ),
                          // const SizedBox(height: 14),
                          Text(
                            'Carregando dados...',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Text(
              'Desenvolvido por Joelmir Rogério Carvalho',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildErro(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 56,
                    color: scheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Não foi possível inicializar o aplicativo',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _erro ?? 'Erro desconhecido.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _inicializar,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
