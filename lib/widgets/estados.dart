import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Estado de lista vacía con una acción opcional.
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({
    super.key,
    required this.icono,
    required this.titulo,
    required this.mensaje,
    this.accion,
    this.textoAccion,
  });

  final IconData icono;
  final String titulo;
  final String mensaje;
  final VoidCallback? accion;
  final String? textoAccion;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 64, color: AppColors.primario.withValues(alpha: 0.6)),
            const SizedBox(height: 12),
            Text(titulo, style: t.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(mensaje, style: t.bodyLarge, textAlign: TextAlign.center),
            if (accion != null && textoAccion != null) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: accion,
                icon: const Icon(Icons.add),
                label: Text(textoAccion!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Estado de error (p. ej. sin conexión) con botón de reintentar.
class VistaError extends StatelessWidget {
  const VistaError({super.key, required this.mensaje, required this.reintentar});

  final String mensaje;
  final VoidCallback reintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 64, color: AppColors.omitida),
            const SizedBox(height: 12),
            Text(mensaje,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: reintentar,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

void mostrarMensaje(BuildContext context, String texto, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(texto, style: const TextStyle(fontSize: 16)),
      backgroundColor: error ? AppColors.omitida : AppColors.primarioOscuro,
      behavior: SnackBarBehavior.floating,
    ));
}
