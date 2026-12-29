import 'package:flutter/material.dart';

import '../core/utils/platform_utils.dart';

/// Exibe [Scrollbar] permanente no Windows/desktop mantendo rolagem nativa no Android.
class AdaptiveScrollbar extends StatelessWidget {
  const AdaptiveScrollbar({
    super.key,
    required this.child,
    this.controller,
  });

  final Widget child;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    if (PlatformUtils.isDesktop) {
      return Scrollbar(
        controller: controller,
        thumbVisibility: true,
        trackVisibility: true,
        interactive: true,
        child: child,
      );
    }
    return Scrollbar(
      controller: controller,
      child: child,
    );
  }
}

