import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../services/app_state.dart';
import '../services/medicamento_service.dart';
import '../services/notification_service.dart';
import '../services/sin_conexion.dart';
import '../utils/errores.dart';
import '../widgets/estados.dart';
import 'bienvenida_screen.dart';
import 'historial_screen.dart';
import 'hoy_screen.dart';
import 'medicamentos_screen.dart';

/// Contenedor principal con navegación inferior: Hoy · Medicamentos · Historial.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _pestana = 0;
  final _notif = NotificationService.instancia;
  Timer? _latido;

  @override
  void initState() {
    super.initState();
    _notif.respuesta.addListener(_alTocarNotificacion);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _arranque());
    // Cada 45 s revisa si volvió internet para enviar lo pendiente.
    _latido = Timer.periodic(const Duration(seconds: 45), (_) => _revisarRed());
  }

  @override
  void dispose() {
    _notif.respuesta.removeListener(_alTocarNotificacion);
    WidgetsBinding.instance.removeObserver(this);
    _latido?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppState.sincronizarPendientes();
      AppState.avisarCambio();
    }
  }

  Future<void> _revisarRed() async {
    final sc = SinConexion.instancia;
    if (!sc.sinRed.value && await sc.cuantasPendientes() == 0) return;
    await AppState.sincronizarPendientes();
    AppState.avisarCambio(); // recarga; si hay red, quita el aviso
  }

  Future<void> _arranque() async {
    final bool permitido;
    if (!await BienvenidaScreen.yaVista() && mounted) {
      // Primera vez: la bienvenida explica y pide el permiso.
      await Navigator.of(context).push(MaterialPageRoute(
          fullscreenDialog: true, builder: (_) => const BienvenidaScreen()));
      permitido = true; // ya se explicó ahí; no repetimos el aviso
    } else {
      permitido = await _notif.pedirPermiso();
    }
    if (!permitido && mounted) {
      mostrarMensaje(
        context,
        'Sin permiso de notificaciones no podremos recordarte tus tomas. '
        'Actívalo en Ajustes > Apps > TomaYa.',
        error: true,
      );
    }
    try {
      await AppState.sincronizarRecordatorios();
    } catch (_) {
      // Sin internet: se conservan los recordatorios ya programados.
    }
    await AppState.sincronizarPendientes();
    // Notificación pendiente de cuando la app estaba cerrada.
    if (_notif.respuesta.value != null) _alTocarNotificacion();
  }

  Future<void> _alTocarNotificacion() async {
    final r = _notif.respuesta.value;
    if (r == null) return;
    _notif.respuesta.value = null;
    setState(() => _pestana = 0);

    final partes = (r.payload ?? '').split('|');
    if (partes.length != 2) return;
    final medId = partes[0];
    final hora = partes[1];

    try {
      final meds = await MedicamentoService.instancia.listar();
      final coincidencias = meds.where((m) => m.id == medId).toList();
      if (coincidencias.isEmpty) return;
      final m = coincidencias.first;

      if (r.actionId == NotificationService.accionTomado) {
        final msg = await AppState.confirmarToma(m, hora);
        if (mounted) mostrarMensaje(context, msg);
      } else if (r.actionId == NotificationService.accionPosponer) {
        await _notif.posponer(
            r.payload!, '${m.nombre} · ${m.dosis} · era a las $hora');
        if (mounted) mostrarMensaje(context, 'Te avisamos de nuevo en 10 min.');
      } else if (r.notificationResponseType ==
          NotificationResponseType.selectedNotification) {
        AppState.avisarCambio();
      }
    } catch (e) {
      if (mounted) mostrarMensaje(context, mensajeDeError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _pestana,
        children: const [
          HoyScreen(),
          MedicamentosScreen(),
          HistorialScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        onDestinationSelected: (i) {
          setState(() => _pestana = i);
          AppState.avisarCambio(); // recarga datos al cambiar de pestaña
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Hoy',
          ),
          NavigationDestination(
            icon: Icon(Icons.medication_outlined),
            selectedIcon: Icon(Icons.medication),
            label: 'Medicamentos',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Historial',
          ),
        ],
      ),
    );
  }
}
