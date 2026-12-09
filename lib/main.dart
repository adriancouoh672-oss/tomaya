import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/env.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home_shell.dart';
import 'services/app_state.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!Env.configurado) {
    runApp(const _FaltaConfiguracion());
    return;
  }

  await Supabase.initialize(
    url: Env.supabaseUrl,
    anonKey: Env.supabaseAnonKey,
  );
  await NotificationService.instancia.iniciar();

  runApp(const TomaYaApp());
}

class TomaYaApp extends StatelessWidget {
  const TomaYaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TomaYa',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: AppState.mensajes,
      theme: AppTheme.claro,
      home: const _Puerta(),
    );
  }
}

/// Muestra el inicio de sesión o la app según haya sesión abierta.
class _Puerta extends StatelessWidget {
  const _Puerta();

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) {
        final sesion = auth.currentSession;
        return sesion == null ? const LoginScreen() : const HomeShell();
      },
    );
  }
}

/// Pantalla que aparece si se compiló sin env.json.
class _FaltaConfiguracion extends StatelessWidget {
  const _FaltaConfiguracion();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.claro,
      home: const Scaffold(
        body: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Text(
              'Falta la configuración de Supabase.\n\n'
              'Compila con:\nflutter run --dart-define-from-file=env.json',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18),
            ),
          ),
        ),
      ),
    );
  }
}
