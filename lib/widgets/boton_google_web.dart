import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

/// En la web Google exige que se use su propio botón.
/// [ancho] es el de los demás botones (Google admite hasta 400).
/// [marcador] es un botón igual que se ve mientras carga el de Google,
/// que al cargar da saltos de tamaño; luego el de Google aparece suave.
///
/// Google dibuja el botón en un iframe con márgenes negativos: su borde de
/// foco sobresale unos px por cada lado. La vista HTML recorta todo lo que
/// sale de su caja, así que se le da una caja más grande ([_holgura]) que
/// el botón visible, para que el borde no quede cortado al tocarlo.
const double _holgura = 12;

Widget botonGoogleWeb(double ancho, Widget marcador) =>
    _BotonGoogleWeb(ancho: ancho, marcador: marcador);

class _BotonGoogleWeb extends StatefulWidget {
  const _BotonGoogleWeb({required this.ancho, required this.marcador});

  final double ancho;
  final Widget marcador;

  @override
  State<_BotonGoogleWeb> createState() => _BotonGoogleWebState();
}

class _BotonGoogleWebState extends State<_BotonGoogleWeb> {
  bool _listo = false;
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    _espera = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _listo = true);
    });
  }

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ancho = widget.ancho;
    return SizedBox(
      width: ancho,
      height: 40,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: widget.marcador),
          Positioned.fill(
            child: AnimatedOpacity(
              opacity: _listo ? 1 : 0,
              duration: const Duration(milliseconds: 250),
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
            ),
          ),
        ],
      ),
    );
  }
}
