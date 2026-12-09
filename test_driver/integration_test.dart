import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Guarda cada captura de la prueba de integración en docs/evidencias.
Future<void> main() async {
  await integrationDriver(
    onScreenshot: (String nombre, List<int> bytes,
        [Map<String, Object?>? args]) async {
      final archivo = File('docs/evidencias/$nombre.png');
      await archivo.create(recursive: true);
      await archivo.writeAsBytes(bytes);
      return true;
    },
  );
}
