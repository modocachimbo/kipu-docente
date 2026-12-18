import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

/// En la web Google exige que se use su propio botón.
/// [ancho] es el de los demás botones (Google admite hasta 400).
/// No se le fuerza el tamaño: el botón de Google mide su propio marco
/// (unos 44 de alto con el borde de foco) y si se recorta queda cortado.
Widget botonGoogleWeb(double ancho) => SizedBox(
  height: 44,
  child: Center(
    child: web.renderButton(
      configuration: web.GSIButtonConfiguration(
        type: web.GSIButtonType.standard,
        theme: web.GSIButtonTheme.outline,
        size: web.GSIButtonSize.large,
        text: web.GSIButtonText.continueWith,
        shape: web.GSIButtonShape.pill,
        locale: 'es',
        minimumWidth: ancho,
      ),
    ),
  ),
);
