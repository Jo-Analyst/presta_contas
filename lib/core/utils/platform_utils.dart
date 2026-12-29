import 'dart:io';

import 'package:flutter/foundation.dart';

/// Detecção segura de plataforma para alternância Android vs Windows desktop.
class PlatformUtils {
  PlatformUtils._();

  static bool get isWindowsDesktop => !kIsWeb && Platform.isWindows;

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  /// Define quando adotar layout expandido (Windows / telas largas).
  static bool useDesktopLayout(double width) => isDesktop || width >= 900;
}

