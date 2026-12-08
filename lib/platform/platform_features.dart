import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Qué puede hacer cada plataforma. Mismo producto, distintas capacidades.
class PlatformFeatures {
  static bool get isWeb => kIsWeb;
  static bool get isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get isWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Windows: importar packs de preguntas desde un CSV del disco.
  static bool get canImportPacksFromFile => isWindows;

  /// Web: la URL de la sala se puede compartir como enlace.
  static bool get canShareRoomLink => isWeb;

  /// Android: vibración al responder y al revelar el resultado.
  static Future<void> answerFeedback({required bool correct}) async {
    if (!isAndroid) return;
    if (correct) {
      await HapticFeedback.mediumImpact();
    } else {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await HapticFeedback.heavyImpact();
    }
  }

  static Future<void> tapFeedback() async {
    if (isAndroid) await HapticFeedback.selectionClick();
  }

  static String get name {
    if (isWeb) return 'Web';
    if (isAndroid) return 'Android';
    if (isWindows) return 'Windows';
    return defaultTargetPlatform.name;
  }
}
