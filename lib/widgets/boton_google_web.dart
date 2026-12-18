import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

/// En la web Google exige que se use su propio botón.
/// [ancho] es el de los demás botones (Google admite hasta 400).
Widget botonGoogleWeb(double ancho) => SizedBox(
  height: 40,
  width: ancho,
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
);
