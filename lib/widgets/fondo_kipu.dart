import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme.dart';

/// Degradado con el color elegido por el docente y círculos suaves.
class FondoKipu extends StatelessWidget {
  const FondoKipu({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(KipuColores.morado, Colors.white, .1)!,
          KipuColores.morado,
          Color.lerp(KipuColores.moradoOscuro, Colors.black, .18)!,
        ],
      ),
    ),
    child: const CustomPaint(painter: _Circulos()),
  );
}

class _Circulos extends CustomPainter {
  const _Circulos();

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = Colors.white.withValues(alpha: .06);
    final r = math.max(s.width, s.height);
    canvas
      ..clipRect(Offset.zero & s)
      ..drawCircle(Offset(s.width * .02, s.height * .06), r * .24, p)
      ..drawCircle(Offset(s.width * 1.02, s.height * .34), r * .2, p)
      ..drawCircle(Offset(s.width * .3, s.height * 1.04), r * .3, p);
  }

  @override
  bool shouldRepaint(_Circulos old) => false;
}

/// Logo de Kipu Docente en blanco, para fondos de color.
class LogoBlanco extends StatelessWidget {
  final double alto;
  const LogoBlanco({super.key, required this.alto});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/logo/kipu-logo-horizontal-blanco.svg',
    height: alto,
    semanticsLabel: 'Kipu Docente',
  );
}

/// Tarjeta blanca que va sobre [FondoKipu] en la computadora.
class TarjetaSobreFondo extends StatelessWidget {
  final double ancho;
  final EdgeInsets margen;
  final Widget child;
  const TarjetaSobreFondo({
    super.key,
    required this.ancho,
    required this.margen,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(maxWidth: ancho),
    width: double.infinity,
    padding: margen,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(32),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33101342),
          blurRadius: 50,
          offset: Offset(0, 20),
        ),
      ],
    ),
    child: child,
  );
}

/// Celular: cabecera sobre el fondo de color y, debajo, una hoja blanca que
/// llega hasta el borde de abajo aunque el contenido sea corto.
class HojaSobreFondo extends StatelessWidget {
  final Widget cabecera;
  final Widget child;
  const HojaSobreFondo({
    super.key,
    required this.cabecera,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: cabecera),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            padding: EdgeInsets.fromLTRB(
              22,
              22,
              22,
              20 + MediaQuery.paddingOf(context).bottom,
            ),
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: child,
            ),
          ),
        ),
      ],
    ),
  );
}
