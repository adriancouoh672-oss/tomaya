import 'package:flutter/material.dart';

import '../models/medicamento.dart';
import '../utils/errores.dart';
import '../utils/fechas.dart';
import 'medicamento_service.dart';
import 'sin_conexion.dart';
import 'notification_service.dart';
import 'toma_service.dart';

/// Estado compartido mínimo y acciones que combinan varios servicios.
class AppState {
  AppState._();

  /// Se incrementa cuando cambian los datos para que las pantallas recarguen.
  static final cambios = ValueNotifier<int>(0);

  static void avisarCambio() => cambios.value++;

  /// Permite mostrar mensajes aunque la pantalla que los pidió ya se cerró.
  static final mensajes = GlobalKey<ScaffoldMessengerState>();

  static void mostrar(String texto, {bool error = false}) {
    mensajes.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(texto, style: const TextStyle(fontSize: 16)),
        backgroundColor:
            error ? const Color(0xFFDC2626) : const Color(0xFF115E59),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: error ? 8 : 4),
      ));
  }

  /// Programa los recordatorios sin bloquear la pantalla. Si falla, el
  /// medicamento ya quedó guardado y solo se avisa del problema.
  static Future<void> sincronizarEnSegundoPlano() async {
    try {
      await sincronizarRecordatorios();
    } catch (e) {
      debugPrint('Error al programar recordatorios: $e');
      mostrar('Se guardó, pero no se pudieron programar los recordatorios: $e',
          error: true);
    }
  }

  /// Confirma una toma: guarda en Supabase, descuenta existencias y avisa
  /// si quedan pocas pastillas. Devuelve el mensaje para el usuario.
  /// Si falla (p. ej. sin internet) lanza la excepción: nunca se muestra
  /// una confirmación falsa.
  static Future<String> confirmarToma(Medicamento m, String hora) async {
    final sc = SinConexion.instancia;
    final fecha = Fechas.iso(DateTime.now());
    final enCola = (await sc.pendientes()).any((t) =>
        t.medicamentoId == m.id &&
        t.horaProgramada == hora &&
        Fechas.iso(t.fecha) == fecha);
    if (enCola) return '${m.nombre} de las $hora ya estaba registrada.';

    final bool nueva;
    try {
      nueva = await TomaService.instancia.registrar(m, hora);
    } catch (e) {
      if (!esErrorDeRed(e)) rethrow;
      // Sin internet: se guarda en el teléfono y se envía después.
      await sc.encolar(m.id, fecha, hora);
      sc.sinRed.value = true;
      avisarCambio();
      return 'Sin conexión: la toma de ${m.nombre} quedó guardada en el '
          'teléfono y se enviará cuando vuelva internet.';
    }
    if (!nueva) return '${m.nombre} de las $hora ya estaba registrada.';
    final actualizado =
        await MedicamentoService.instancia.descontarExistencias(m);
    if (actualizado.existenciasBajas) {
      try {
        await NotificationService.instancia.avisarExistenciasBajas(actualizado);
      } catch (e) {
        debugPrint('Aviso de existencias falló: $e');
      }
    }
    avisarCambio();
    return 'Listo: ${m.nombre} de las $hora registrada.';
  }

  /// Envía las tomas guardadas sin conexión. Se llama al abrir la app,
  /// al volver a ella y cada cierto tiempo mientras está abierta.
  static bool _sincronizando = false;
  static Future<void> sincronizarPendientes() async {
    if (_sincronizando) return;
    _sincronizando = true;
    try {
      final n = await SinConexion.instancia.sincronizar((medId) async {
        final meds = await MedicamentoService.instancia.listar();
        for (final m in meds.where((x) => x.id == medId)) {
          await MedicamentoService.instancia.descontarExistencias(m);
        }
      });
      if (n > 0) {
        SinConexion.instancia.sinRed.value = false;
        avisarCambio();
        mostrar(n == 1
            ? 'Se envió 1 toma guardada sin conexión.'
            : 'Se enviaron $n tomas guardadas sin conexión.');
      }
    } catch (e) {
      debugPrint('Sincronización pendiente: $e');
    } finally {
      _sincronizando = false;
    }
  }

  /// Vuelve a programar los recordatorios con los medicamentos actuales.
  static Future<void> sincronizarRecordatorios() async {
    final meds = await MedicamentoService.instancia.listar(soloActivos: true);
    await NotificationService.instancia.reprogramar(meds);
  }
}
