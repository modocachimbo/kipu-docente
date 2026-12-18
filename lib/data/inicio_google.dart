import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'drive.dart';

/// Datos que Google comparte al entrar: solo lo necesario para la cuenta.
class PerfilGoogle {
  final String correo;
  final String nombre;
  const PerfilGoogle(this.correo, this.nombre);
}

/// Inicio de sesión con Google. Usa las mismas credenciales que Drive
/// (driveClientIdWeb y, en Android, el cliente con la huella SHA-1).
class InicioGoogle {
  InicioGoogle._();
  static final instancia = InicioGoogle._();

  bool get disponible => DriveKipu.instancia.disponible;

  /// En Android se abre la ventana de Google al tocar el botón. En la web
  /// Google exige su propio botón (ver boton_google.dart).
  bool get conBotonPropio => kIsWeb;

  /// Avisa cada vez que alguien entra con el botón de Google de la web.
  Stream<PerfilGoogle> get entradas async* {
    await iniciarGoogle();
    await for (final e in GoogleSignIn.instance.authenticationEvents) {
      if (e is GoogleSignInAuthenticationEventSignIn) yield _perfil(e.user);
    }
  }

  /// Android: abre la ventana de Google. Devuelve null si la persona la
  /// cierra sin elegir cuenta.
  Future<PerfilGoogle?> entrar() async {
    await iniciarGoogle();
    try {
      final u = await GoogleSignIn.instance.authenticate();
      return _perfil(u);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
  }

  PerfilGoogle _perfil(GoogleSignInAccount u) =>
      PerfilGoogle(u.email, u.displayName ?? '');

  Future<void> salir() async {
    try {
      await iniciarGoogle();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
