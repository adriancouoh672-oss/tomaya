import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_service.dart';
import '../theme/app_theme.dart';

/// Bienvenida de 3 pasos que se muestra la primera vez.
/// Explica para qué sirve cada permiso antes de pedirlo.
class BienvenidaScreen extends StatefulWidget {
  const BienvenidaScreen({super.key});

  static const _clave = 'bienvenida_vista_v1';

  /// ¿Ya la vio este teléfono?
  static Future<bool> yaVista() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_clave) ?? false;
    } catch (_) {
      return true; // si falla el almacenamiento, no bloquea la app
    }
  }

  static Future<void> marcarVista() async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_clave, true);
    } catch (_) {}
  }

  @override
  State<BienvenidaScreen> createState() => _BienvenidaScreenState();
}

class _BienvenidaScreenState extends State<BienvenidaScreen> {
  final _paginas = PageController();
  int _actual = 0;
  bool? _permitido; // resultado del permiso de notificaciones

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  void _siguiente() => _paginas.nextPage(
      duration: const Duration(milliseconds: 300), curve: Curves.easeOut);

  Future<void> _pedirNotificaciones() async {
    final ok = await NotificationService.instancia.pedirPermiso();
    if (!mounted) return;
    setState(() => _permitido = ok);
    if (ok) _siguiente();
  }

  Future<void> _terminar() async {
    await BienvenidaScreen.marcarVista();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topRight,
                child: TextButton(
                  onPressed: _terminar,
                  child: const Text('Saltar'),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _paginas,
                  onPageChanged: (i) => setState(() => _actual = i),
                  children: [
                    const _Pagina(
                      icono: Icons.medication_rounded,
                      titulo: 'Registra tus medicamentos',
                      texto: 'Pastillas, jarabes, gotas o cremas: anota la '
                          'dosis, cada cuándo y, si quieres, una foto de la '
                          'caja para no confundirte.',
                    ),
                    _Pagina(
                      icono: Icons.notifications_active_rounded,
                      titulo: 'Te avisamos a la hora',
                      texto: 'Para recordarte cada toma necesitamos permiso '
                          'de notificaciones. Las usamos solo para tus '
                          'recordatorios y para avisarte si se acaba un '
                          'medicamento.',
                      extra: _permitido == false
                          ? const Text(
                              'Sin este permiso no podremos recordarte. Puedes '
                              'activarlo después en Ajustes › Apps › TomaYa › '
                              'Notificaciones.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: AppColors.omitida, fontSize: 15),
                            )
                          : null,
                    ),
                    const _Pagina(
                      icono: Icons.lock_rounded,
                      titulo: 'Tus datos son tuyos',
                      texto: 'Solo tú ves tus medicamentos. Los recordatorios '
                          'llegan aunque no tengas internet, y las tomas que '
                          'registres sin conexión se guardan y se envían '
                          'después.\n\nLa cámara solo se abre cuando tú '
                          'tocas “Cámara”.',
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.all(4),
                      width: i == _actual ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _actual
                            ? AppColors.primario
                            : AppColors.primario.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: SizedBox(
                  width: double.infinity,
                  child: switch (_actual) {
                    0 => FilledButton(
                        onPressed: _siguiente, child: const Text('Siguiente')),
                    1 => Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton(
                            onPressed: _pedirNotificaciones,
                            child: const Text('Permitir notificaciones'),
                          ),
                          TextButton(
                            onPressed: _siguiente,
                            child: const Text('Ahora no'),
                          ),
                        ],
                      ),
                    _ => FilledButton(
                        onPressed: _terminar, child: const Text('Empezar')),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pagina extends StatelessWidget {
  const _Pagina(
      {required this.icono,
      required this.titulo,
      required this.texto,
      this.extra});
  final IconData icono;
  final String titulo;
  final String texto;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        children: [
          const SizedBox(height: 24),
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              color: AppColors.primario.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icono, size: 72, color: AppColors.primario),
          ),
          const SizedBox(height: 32),
          Text(titulo,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          Text(texto,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, height: 1.4)),
          if (extra != null) ...[const SizedBox(height: 16), extra!],
        ],
      ),
    );
  }
}
