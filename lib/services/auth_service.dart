import 'package:supabase_flutter/supabase_flutter.dart';

/// Registro, inicio y cierre de sesión con Supabase Auth.
class AuthService {
  AuthService._();
  static final instancia = AuthService._();

  SupabaseClient get _db => Supabase.instance.client;

  User? get usuario => _db.auth.currentUser;
  bool get haySesion => _db.auth.currentSession != null;
  Stream<AuthState> get cambios => _db.auth.onAuthStateChange;

  /// Devuelve true si la sesión quedó abierta. Devuelve false si Supabase
  /// pide confirmar el correo antes de entrar.
  Future<bool> registrar(String correo, String contrasena) async {
    final r = await _db.auth.signUp(
      email: correo.trim(),
      password: contrasena,
    );
    return r.session != null;
  }

  Future<void> iniciarSesion(String correo, String contrasena) async {
    await _db.auth.signInWithPassword(
      email: correo.trim(),
      password: contrasena,
    );
  }

  Future<void> cerrarSesion() => _db.auth.signOut();
}
