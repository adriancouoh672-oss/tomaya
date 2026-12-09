import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/errores.dart';
import '../../utils/validadores.dart';

/// Inicio de sesión y registro en una sola pantalla.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  bool _registro = false;
  bool _cargando = false;
  bool _ocultar = true;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final auth = AuthService.instancia;
      if (_registro) {
        final entro = await auth.registrar(_correo.text, _contrasena.text);
        if (!entro && mounted) {
          setState(() => _registro = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Cuenta creada. Revisa tu correo para confirmarla '
                'y después inicia sesión.'),
          ));
        }
      } else {
        await auth.iniciarSesion(_correo.text, _contrasena.text);
      }
      // Si hay sesión, la pantalla raíz cambia sola a la app.
    } catch (e) {
      setState(() => _error = mensajeDeError(e));
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.medication_rounded,
                      size: 72, color: AppColors.primario),
                  const SizedBox(height: 8),
                  Text('TomaYa',
                      textAlign: TextAlign.center,
                      style: t.headlineSmall
                          ?.copyWith(color: AppColors.primario, fontSize: 34)),
                  const SizedBox(height: 4),
                  Text('Tus medicamentos, a tiempo.',
                      textAlign: TextAlign.center, style: t.bodyLarge),
                  const SizedBox(height: 32),
                  Text(_registro ? 'Crear cuenta' : 'Iniciar sesión',
                      style: t.titleLarge),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _correo,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Correo',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                    validator: Validadores.correo,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _contrasena,
                    obscureText: _ocultar,
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: _ocultar ? 'Mostrar' : 'Ocultar',
                        icon: Icon(
                            _ocultar ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _ocultar = !_ocultar),
                      ),
                    ),
                    validator: Validadores.contrasena,
                    onFieldSubmitted: (_) => _enviar(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!,
                        style: const TextStyle(
                            color: AppColors.omitida, fontSize: 16)),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _cargando ? null : _enviar,
                    child: _cargando
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                                strokeWidth: 3, color: Colors.white),
                          )
                        : Text(_registro ? 'Crear cuenta' : 'Entrar'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _cargando
                        ? null
                        : () => setState(() {
                              _registro = !_registro;
                              _error = null;
                            }),
                    child: Text(_registro
                        ? '¿Ya tienes cuenta? Inicia sesión'
                        : '¿No tienes cuenta? Regístrate'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
