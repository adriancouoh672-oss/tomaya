import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../config/env.dart';
import '../models/medicamento.dart';
import '../utils/fechas.dart';

/// Recordatorios locales: la función que justifica que TomaYa sea móvil.
/// Las notificaciones se programan en el teléfono, así que llegan a la
/// hora exacta aunque no haya internet y la app esté cerrada.
class NotificationService {
  NotificationService._();
  static final instancia = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();

  /// Última notificación que tocó el usuario (o el botón "Tomado").
  /// La pantalla principal escucha este valor.
  final respuesta = ValueNotifier<NotificationResponse?>(null);

  static const accionTomado = 'tomado';
  static const accionPosponer = 'posponer';
  static const _idPosponer = 900000;
  static const _idExistencias = 800000;
  static const _maxRecordatorios = 400;

  static const _detallesRecordatorio = NotificationDetails(
    android: AndroidNotificationDetails(
      'recordatorios',
      'Recordatorios de medicamentos',
      channelDescription: 'Avisos a la hora de cada toma',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction(
          accionTomado,
          'Tomado',
          showsUserInterface: true,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          accionPosponer,
          'Posponer 10 min',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    ),
  );

  static const _detallesExistencias = NotificationDetails(
    android: AndroidNotificationDetails(
      'existencias',
      'Existencias bajas',
      channelDescription: 'Aviso cuando quedan pocas pastillas',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  Future<void> iniciar() async {
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation(Env.zonaHoraria));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    const init = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(
      init,
      onDidReceiveNotificationResponse: (r) => respuesta.value = r,
    );

    // Si la app estaba cerrada y se abrió desde una notificación.
    final lanzamiento = await _plugin.getNotificationAppLaunchDetails();
    if (lanzamiento != null && lanzamiento.didNotificationLaunchApp) {
      respuesta.value = lanzamiento.notificationResponse;
    }
  }

  /// Android 13+ pide permiso para mostrar notificaciones.
  Future<bool> pedirPermiso() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    try {
      final ok = await android.requestNotificationsPermission();
      return ok ?? true;
    } on PlatformException catch (e) {
      // Ya hay una solicitud abierta (por ejemplo, al cambiar de cuenta
      // con el aviso del sistema en pantalla): no se repite.
      debugPrint('Solicitud de permiso omitida: ${e.code}');
      return true;
    }
  }

  /// Borra todos los recordatorios y los vuelve a crear con la lista
  /// actual. Se llama al iniciar sesión y tras cada cambio.
  Future<void> reprogramar(List<Medicamento> meds) async {
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('cancelAll falló: $e');
    }
    final hoy = Fechas.soloFecha(DateTime.now());
    var id = 1;
    Object? primerError;
    for (final m in meds) {
      if (!m.activo) continue;
      if (m.fechaFin != null && Fechas.soloFecha(m.fechaFin!).isBefore(hoy)) {
        continue;
      }
      if (m.esSegunNecesidad) continue; // sin horario, sin recordatorio
      for (final h in m.horas) {
        final p = Fechas.parseHora(h);
        if (p == null) continue;
        for (final (cuando, repetir) in _ocurrencias(m, p.$1, p.$2)) {
          if (id > _maxRecordatorios) break; // Android limita las alarmas
          try {
            await _programar(
              id++,
              'Hora de tu medicamento',
              '${m.nombre} · ${m.resumen} · $h',
              cuando,
              '${m.id}|$h',
              repetir: repetir,
            );
          } catch (e) {
            // Un recordatorio que falla no debe impedir programar los demás.
            debugPrint('No se pudo programar ${m.nombre} $h: $e');
            primerError ??= e;
          }
        }
      }
    }
    if (primerError != null) throw primerError;
  }

  Future<void> cancelarTodo() => _plugin.cancelAll();

  /// Repite el aviso en 10 minutos (botón "Posponer").
  Future<void> posponer(String payload, String cuerpo) async {
    final cuando =
        tz.TZDateTime.now(tz.local).add(const Duration(minutes: 10));
    await _programar(
      _idPosponer + DateTime.now().second,
      'Recordatorio pospuesto',
      cuerpo,
      cuando,
      payload,
      repetir: null,
    );
  }

  Future<void> avisarExistenciasBajas(Medicamento m) async {
    await _plugin.show(
      _idExistencias + (m.id.hashCode & 0xFFFF),
      'Se está acabando tu medicamento',
      '${m.nombre}: quedan ${Medicamento.numero(m.existencias ?? 0)} '
          '${m.unidad}, alcanza para ${m.diasRestantes} día(s).',
      _detallesExistencias,
    );
  }

  /// Siguiente ocurrencia de HH:mm a partir de ahora (o de la fecha de
  /// inicio del tratamiento si aún no llega).
  /// Fechas a programar para una hora de un medicamento, según su
  /// frecuencia. Las diarias y semanales se repiten solas; las de
  /// "cada N días" se programan una por una (las próximas 8) y se
  /// renuevan cada vez que se abre la app.
  List<(tz.TZDateTime, DateTimeComponents?)> _ocurrencias(
      Medicamento m, int hora, int minuto) {
    switch (m.frecuencia) {
      case Frecuencia.diaria:
      case Frecuencia.intervalo:
        return [
          (_proxima(hora, minuto, desde: m.fechaInicio), DateTimeComponents.time)
        ];
      case Frecuencia.diasSemana:
        return [
          for (final d in m.diasSemana)
            (
              _proximaEnDia(d, hora, minuto, desde: m.fechaInicio),
              DateTimeComponents.dayOfWeekAndTime
            )
        ];
      case Frecuencia.cadaNDias:
        final ahora = tz.TZDateTime.now(tz.local);
        final lista = <(tz.TZDateTime, DateTimeComponents?)>[];
        for (var k = 0; k <= 120 && lista.length < 8; k++) {
          final dia = DateTime(ahora.year, ahora.month, ahora.day + k);
          if (!m.aplicaEn(dia)) continue;
          final t = tz.TZDateTime(
              tz.local, dia.year, dia.month, dia.day, hora, minuto);
          if (t.isAfter(ahora)) lista.add((t, null));
        }
        return lista;
      case Frecuencia.necesidad:
        return const [];
    }
  }

  /// Próximo [diaSemana] (1 = lunes) a la hora indicada.
  tz.TZDateTime _proximaEnDia(int diaSemana, int hora, int minuto,
      {DateTime? desde}) {
    final ahora = tz.TZDateTime.now(tz.local);
    var base = ahora;
    if (desde != null) {
      final inicio = tz.TZDateTime(tz.local, desde.year, desde.month, desde.day);
      if (inicio.isAfter(ahora)) base = inicio;
    }
    var t = tz.TZDateTime(
        tz.local, base.year, base.month, base.day, hora, minuto);
    while (t.weekday != diaSemana || !t.isAfter(ahora)) {
      t = tz.TZDateTime(tz.local, t.year, t.month, t.day + 1, hora, minuto);
    }
    return t;
  }

  tz.TZDateTime _proxima(int hora, int minuto, {DateTime? desde}) {
    final ahora = tz.TZDateTime.now(tz.local);
    var base = ahora;
    if (desde != null) {
      final inicio = tz.TZDateTime(tz.local, desde.year, desde.month, desde.day);
      if (inicio.isAfter(ahora)) base = inicio;
    }
    var t = tz.TZDateTime(
        tz.local, base.year, base.month, base.day, hora, minuto);
    if (!t.isAfter(ahora)) t = t.add(const Duration(days: 1));
    return t;
  }

  Future<void> _programar(
    int id,
    String titulo,
    String cuerpo,
    tz.TZDateTime cuando,
    String payload, {
    required DateTimeComponents? repetir,
  }) async {
    Future<void> intentar(AndroidScheduleMode modo) => _plugin.zonedSchedule(
          id,
          titulo,
          cuerpo,
          cuando,
          _detallesRecordatorio,
          androidScheduleMode: modo,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: repetir,
          payload: payload,
        );
    try {
      await intentar(AndroidScheduleMode.exactAllowWhileIdle);
    } on PlatformException catch (e) {
      // Si el sistema no permite alarmas exactas, usamos el modo aproximado.
      debugPrint('Alarma exacta no permitida (${e.code}); modo aproximado');
      await intentar(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }
}
