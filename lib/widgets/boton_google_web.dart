import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

/// En la web Google exige que se use su propio botón.
/// [ancho] es el de los demás botones (Google admite hasta 400).
///
/// Google dibuja el botón en un iframe con márgenes negativos: su borde de
/// foco sobresale unos px por cada lado. La vista HTML recorta todo lo que
/// sale de su caja, así que se le da una caja más grande ([_holgura]) que
/// el botón visible, para que el borde no quede cortado al tocarlo.
const double _holgura = 12;

Widget botonGoogleWeb(double ancho) => SizedBox(
  width: ancho,
  height: 40,
  child: OverflowBox(
    minWidth: ancho + _holgura * 2,
    maxWidth: ancho + _holgura * 2,
    minHeight: 40 + _holgura,
    maxHeight: 40 + _holgura,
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
