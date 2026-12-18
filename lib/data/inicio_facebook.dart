import 'package:flutter/foundation.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';

/// ID de la app «Kipu Docente» en developers.facebook.com (no es secreto).
/// El token de cliente va en android/app/src/main/res/values/strings.xml.
const facebookAppId = '1151171807896935';

/// Se pone en true cuando en Meta ya está la plataforma Android con el
/// hash de la llave de Play (Configuración › Básica › Android).
const facebookAndroidListo = false;

/// Lo que Facebook comparte al entrar. El correo puede faltar si la persona
/// no tiene uno en Facebook o no da permiso.
class PerfilFacebook {
  final String? correo;
  final String nombre;
  const PerfilFacebook(this.correo, this.nombre);
}

class InicioFacebook {
  InicioFacebook._();
  static final instancia = InicioFacebook._();

  bool get disponible =>
      kIsWeb ||
      (defaultTargetPlatform == TargetPlatform.android && facebookAndroidListo);

  Future<void>? _listo;

  /// En la web carga el SDK de Facebook. Se llama al abrir la pantalla de
  /// entrada para que la ventana de Facebook abra al tocar el botón.
  Future<void> preparar() => _listo ??= kIsWeb
      ? FacebookAuth.i.webAndDesktopInitialize(
          appId: facebookAppId,
          cookie: true,
          xfbml: false,
          version: 'v23.0',
        )
      : Future.value();

  /// Abre la ventana de Facebook. Devuelve null si la persona la cierra.
  Future<PerfilFacebook?> entrar() async {
    await preparar();
    final r = await FacebookAuth.i.login(
      permissions: const ['email', 'public_profile'],
    );
    switch (r.status) {
      case LoginStatus.success:
        final d = await FacebookAuth.i.getUserData(fields: 'name,email');
        final correo = (d['email'] as String?)?.trim();
        return PerfilFacebook(
          correo == null || correo.isEmpty ? null : correo,
          (d['name'] as String?) ?? '',
        );
      case LoginStatus.cancelled:
        return null;
      default:
        throw Exception(r.message ?? 'Facebook: ${r.status}');
    }
  }

  Future<void> salir() async {
    try {
      await FacebookAuth.i.logOut();
    } catch (_) {}
  }
}
