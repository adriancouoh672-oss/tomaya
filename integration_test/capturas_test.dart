// Prueba de integración que recorre TomaYa en el emulador y guarda
// capturas de cada pantalla en docs/evidencias (evidencia de pruebas).
//
// Se ejecuta con herramientas/12_capturas_automaticas.bat, que pide las
// cuentas de prueba sin guardarlas en el repositorio.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tomaya/main.dart' as app;
import 'package:tomaya/services/app_state.dart';

const correoA = String.fromEnvironment('PRUEBA_CORREO_A');
const claveA = String.fromEnvironment('PRUEBA_CLAVE_A');
const correoB = String.fromEnvironment('PRUEBA_CORREO_B');
const claveB = String.fromEnvironment('PRUEBA_CLAVE_B');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var convertido = false;

  /// Avanza el tiempo sin esperar a que terminen las animaciones
  /// infinitas (los indicadores de carga harían fallar pumpAndSettle).
  Future<void> esperarMs(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// Espera hasta que aparezca [f] (máximo [seg] segundos).
  Future<void> esperarA(WidgetTester t, Finder f, {int seg = 25}) async {
    for (var i = 0; i < seg * 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
      if (f.evaluate().isNotEmpty) return;
    }
    throw TestFailure('No apareció a tiempo: $f');
  }

  Future<void> captura(WidgetTester t, String nombre) async {
    if (!convertido) {
      await binding.convertFlutterSurfaceToImage();
      convertido = true;
    }
    await esperarMs(t, 900);
    await binding.takeScreenshot(nombre);
  }

  /// Todos los textos visibles (para explicar en el registro por qué
  /// falló un paso).
  String textosEnPantalla() => find
      .byType(Text)
      .evaluate()
      .map((e) => (e.widget as Text).data ?? '')
      .where((x) => x.trim().isNotEmpty)
      .join(' | ');

  /// true si [f] encuentra algo (sin fallar con `.first`/`.last` vacíos).
  bool hay(Finder f) {
    try {
      return f.evaluate().isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Hace visible [f]. Las listas solo construyen lo que está en
  /// pantalla, así que si no existe todavía, desplaza la lista hacia
  /// abajo (y luego hacia arriba) hasta encontrarlo.
  Future<void> mostrar(WidgetTester t, Finder f) async {
    if (!hay(f)) {
      final lista = find.byType(ListView);
      if (lista.evaluate().isNotEmpty) {
        for (final dy in [-300.0, 300.0]) {
          for (var i = 0; i < 25 && !hay(f); i++) {
            await t.drag(lista.first, Offset(0, dy), warnIfMissed: false);
            await esperarMs(t, 250);
          }
          if (hay(f)) break;
        }
      }
    }
    if (!hay(f)) {
      throw TestFailure('No se encontró $f. Pantalla: ${textosEnPantalla()}');
    }
    await t.ensureVisible(f.first);
    await esperarMs(t, 300);
  }

  Future<void> tocar(WidgetTester t, Finder f) async {
    // Los avisos flotantes pueden tapar los botones de abajo.
    AppState.mensajes.currentState?.clearSnackBars();
    await esperarMs(t, 400);
    await mostrar(t, f);
    await esperarMs(t, 300);
    await t.tap(f, warnIfMissed: false);
    await esperarMs(t, 600);
  }

  Future<void> escribir(WidgetTester t, String etiqueta, String texto) async {
    final f = find.widgetWithText(TextFormField, etiqueta);
    await mostrar(t, f);
    await t.enterText(f.first, texto);
    await esperarMs(t, 300);
  }

  Future<void> elegir(WidgetTester t, String actual, String opcion) async {
    await tocar(t, find.text(actual));
    await tocar(t, find.text(opcion).last);
  }

  Future<void> iniciarSesion(WidgetTester t, String correo, String clave) async {
    await esperarA(t, find.text('Iniciar sesión'));
    await escribir(t, 'Correo', correo);
    await escribir(t, 'Contraseña', clave);
    await tocar(t, find.text('Entrar'));
  }

  /// Espera a que el inicio de sesión termine: entra a la app o muestra
  /// un error. Devuelve true si entró.
  Future<bool> esperarEntrada(WidgetTester t, {int seg = 30}) async {
    for (var i = 0; i < seg * 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
      if (find.text('Registra tus medicamentos').evaluate().isNotEmpty ||
          find.byType(NavigationBar).evaluate().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  Future<void> cerrarSesion(WidgetTester t) async {
    await Supabase.instance.client.auth.signOut();
    await esperarMs(t, 1500);
  }

  Future<void> irA(WidgetTester t, IconData icono) async {
    await tocar(t, find.byIcon(icono));
    await esperarMs(t, 2500);
  }

  testWidgets('Recorrido completo de TomaYa con capturas', (t) async {
    expect(correoA.isNotEmpty && claveA.isNotEmpty, isTrue,
        reason: 'Faltan las credenciales de la cuenta A');

    // Que se vea la bienvenida otra vez.
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('bienvenida_vista_v1');

    app.main();
    await esperarMs(t, 4000);
    if (Supabase.instance.client.auth.currentSession != null) {
      await cerrarSesion(t);
    }

    // P01 · Inicio de sesión
    await esperarA(t, find.text('Iniciar sesión'));
    await captura(t, 'P01_inicio_sesion');

    // P07a · Validación del inicio de sesión
    await tocar(t, find.text('Entrar'));
    await captura(t, 'P07a_validacion_login');

    // P02 · Bienvenida
    await iniciarSesion(t, correoA, claveA);
    if (!await esperarEntrada(t)) {
      await captura(t, 'X_error_inicio_sesion');
      throw TestFailure('No se pudo iniciar sesión con la cuenta A. '
          'Pantalla: ${textosEnPantalla()}');
    }
    await esperarMs(t, 2000);
    if (find.text('Registra tus medicamentos').evaluate().isNotEmpty) {
      await captura(t, 'P02a_bienvenida_1');
      await tocar(t, find.text('Siguiente'));
      await captura(t, 'P20_bienvenida_permisos');
      await tocar(t, find.text('Ahora no'));
      await captura(t, 'P02b_bienvenida_privacidad');
      await tocar(t, find.text('Empezar'));
    }
    await esperarA(t, find.byType(NavigationBar));
    await esperarMs(t, 3000);
    await captura(t, 'P02c_hoy_inicial');

    // P07b · Validación del formulario
    await irA(t, Icons.medication_outlined);
    await tocar(t, find.text('Agregar').last);
    await esperarA(t, find.text('Nuevo medicamento'));
    await tocar(t, find.text('Guardar'));
    await mostrar(t, find.text('Escribe el nombre del medicamento'));
    await captura(t, 'P07b_validacion_formulario');

    // P03 · Cápsula cada 8 horas, con pocas existencias (aviso a 3 días)
    await elegir(t, 'Pastilla / tableta', 'Cápsula');
    await escribir(t, 'Nombre', 'Amoxicilina');
    await escribir(t, 'Concentración (opcional)', '500 mg');
    await escribir(t, 'Cantidad que tengo', '6');
    await elegir(t, 'Diario a horas fijas', 'Cada cierto número de horas');
    await mostrar(t, find.text('Tomas del día:'));
    await captura(t, 'P03a_formulario_cada_8_horas');
    await tocar(t, find.text('Guardar'));
    await esperarA(t, find.text('Medicamentos'));
    await esperarMs(t, 3000);

    // P04 · Jarabe con decimales, cada 12 horas
    await tocar(t, find.text('Agregar').last);
    await esperarA(t, find.text('Nuevo medicamento'));
    await elegir(t, 'Pastilla / tableta', 'Jarabe / suspensión');
    await escribir(t, 'Nombre', 'Ambroxol');
    await escribir(t, 'Concentración (opcional)', '15 mg/5 ml');
    await escribir(t, 'Cantidad por toma', '7.5');
    await escribir(t, 'Cantidad que tengo', '120');
    await elegir(t, 'Diario a horas fijas', 'Cada cierto número de horas');
    await elegir(t, '8 horas', '12 horas');
    await mostrar(t, find.text('Cantidad por toma'));
    await captura(t, 'P04a_formulario_jarabe');
    await tocar(t, find.text('Guardar'));
    await esperarMs(t, 3000);

    // P17 · Según necesidad
    await tocar(t, find.text('Agregar').last);
    await esperarA(t, find.text('Nuevo medicamento'));
    await escribir(t, 'Nombre', 'Paracetamol');
    await escribir(t, 'Concentración (opcional)', '500 mg');
    await escribir(t, 'Cantidad que tengo', '10');
    await elegir(t, 'Diario a horas fijas', 'Solo cuando lo necesite');
    await tocar(t, find.text('Guardar'));
    await esperarMs(t, 3500);
    await captura(t, 'P03b_lista_medicamentos');

    // Hoy · agenda, toma y según necesidad
    await irA(t, Icons.today_outlined);
    await esperarMs(t, 2000);
    await captura(t, 'P14_hoy_agenda_y_aviso');
    final tomar = find.text('Tomar');
    if (tomar.evaluate().isNotEmpty) {
      await tocar(t, tomar.first);
      await esperarMs(t, 2500);
      await captura(t, 'P06_toma_registrada');
    }
    final tomeUna = find.text('Tomé una');
    var hayTomeUna = true;
    try {
      await mostrar(t, tomeUna);
    } catch (_) {
      hayTomeUna = false;
    }
    if (hayTomeUna) {
      await tocar(t, tomeUna.first);
      await esperarMs(t, 2500);
      await captura(t, 'P17_segun_necesidad');
    }

    // P15 · Detalle y "Compré más"
    await irA(t, Icons.medication_outlined);
    await tocar(t, find.text('Ambroxol').first);
    await esperarA(t, find.text('Detalle'));
    await esperarMs(t, 2500);
    await captura(t, 'P15a_detalle');
    await tocar(t, find.text('Compré más'));
    await t.enterText(find.byType(TextField).last, '60');
    await esperarMs(t, 300);
    await captura(t, 'P15b_compre_mas');
    await tocar(t, find.text('Sumar'));
    await esperarMs(t, 3000);
    await captura(t, 'P15c_existencias_actualizadas');
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await esperarMs(t, 1500);

    // P18 · Historial
    await irA(t, Icons.insights_outlined);
    await esperarMs(t, 2000);
    await captura(t, 'P18a_historial_7_dias');
    await tocar(t, find.text('30 días'));
    await esperarMs(t, 2500);
    await captura(t, 'P18b_historial_30_dias');

    // P09 · Seguridad: la cuenta B no ve los datos de A
    if (correoB.isNotEmpty && claveB.isNotEmpty) {
      await cerrarSesion(t);
      await iniciarSesion(t, correoB, claveB);
      await esperarEntrada(t, seg: 12);
      // Si la cuenta B no existía, se crea.
      if (find.text('Iniciar sesión').evaluate().isNotEmpty) {
        await tocar(t, find.text('¿No tienes cuenta? Regístrate'));
        await escribir(t, 'Correo', correoB);
        await escribir(t, 'Contraseña', claveB);
        await tocar(t, find.text('Crear cuenta').last);
        if (!await esperarEntrada(t, seg: 15)) {
          await captura(t, 'X_error_cuenta_b');
        }
      }
      if (find.byType(NavigationBar).evaluate().isNotEmpty) {
        await irA(t, Icons.medication_outlined);
        await esperarMs(t, 2500);
        await captura(t, 'P09_cuenta_b_sin_datos_de_a');
        await cerrarSesion(t);
        await iniciarSesion(t, correoA, claveA);
        await esperarEntrada(t);
        await esperarA(t, find.byType(NavigationBar));
        await irA(t, Icons.medication_outlined);
        await esperarMs(t, 2500);
        await captura(t, 'P10_cuenta_a_datos_intactos');
      }
    }
  });
}
