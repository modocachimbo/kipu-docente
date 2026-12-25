import 'package:flutter/material.dart';

import '../theme.dart';
import 'cuadrito.dart';
import 'kipu_icono.dart';

/// Ventana centrada con cabecera en el color general de la app.
class Ventana extends StatelessWidget {
  final KipuIcono icono;
  final String titulo;
  final String subtitulo;
  final Widget contenido;

  /// Cabecera y márgenes más bajos, para contenido alto como el calendario.
  final bool compacta;

  const Ventana({
    super.key,
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.contenido,
    this.compacta = false,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: compacta
                  ? const EdgeInsets.fromLTRB(20, 11, 14, 11)
                  : const EdgeInsets.fromLTRB(20, 18, 14, 18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [KipuColores.morado, KipuColores.moradoOscuro],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  KipuIcon(icono, color: Colors.white, size: 32),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          subtitulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: .85),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                    style: IconButton.styleFrom(
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: .6),
                      ),
                    ),
                    icon: const KipuIcon(
                      KipuIcono.cerrar,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: compacta
                    ? const EdgeInsets.fromLTRB(22, 14, 22, 16)
                    : const EdgeInsets.fromLTRB(22, 20, 22, 22),
                child: contenido,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Muestra [builder] en una ventana blanca centrada, en vez de una hoja que
/// sube desde abajo.
Future<T?> ventanaCentrada<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double ancho = 480,
}) => showDialog<T>(
  context: context,
  barrierColor: const Color(0x661F1B2E),
  builder: (ctx) => Dialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    clipBehavior: Clip.antiAlias,
    insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: ancho),
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: builder(ctx),
      ),
    ),
  ),
);

/// Cabecera blanca de una ventana: ícono de color, título y cerrar.
class CabeceraVentana extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String titulo;
  final String subtitulo;
  const CabeceraVentana(
    this.icono,
    this.color,
    this.titulo,
    this.subtitulo, {
    super.key,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Cuadrito(icono, color, tam: 42),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            Text(
              subtitulo,
              style: const TextStyle(fontSize: 13, color: KipuColores.gris),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Cerrar',
        onPressed: () => Navigator.pop(context),
        icon: const KipuIcon(
          KipuIcono.cerrar,
          size: 20,
          color: KipuColores.gris,
        ),
      ),
    ],
  );
}
