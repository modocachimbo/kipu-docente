import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

/// En la web Google exige que se use su propio botón.
Widget botonGoogleWeb() => SizedBox(
  height: 44,
  child: web.renderButton(
    configuration: web.GSIButtonConfiguration(
      type: web.GSIButtonType.standard,
      theme: web.GSIButtonTheme.outline,
      size: web.GSIButtonSize.large,
      text: web.GSIButtonText.continueWith,
      shape: web.GSIButtonShape.pill,
      locale: 'es',
      minimumWidth: 320,
    ),
  ),
);
