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
  final String? subtitulo;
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
            if (subtitulo != null)
              Text(
                subtitulo!,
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

/// Ventana corta para preguntar, avisar o elegir: cabecera con cuadrito de
/// color, contenido y botones del mismo ancho.
class DialogoKipu extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String titulo;
  final String? subtitulo;
  final double ancho;
  final Widget contenido;
  final List<Widget> acciones;

  /// Ponlo en false si [contenido] ya se desplaza solo (un ListView).
  final bool desplaza;

  const DialogoKipu({
    super.key,
    required this.icono,
    required this.color,
    required this.titulo,
    required this.contenido,
    this.subtitulo,
    this.ancho = 420,
    this.acciones = const [],
    this.desplaza = true,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    const apretado = ButtonStyle(
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      ),
    );
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: ancho),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 10, 12),
              child: CabeceraVentana(icono, color, titulo, subtitulo),
            ),
            Flexible(
              child: desplaza
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(fontSize: 14.5, height: 1.4),
                        child: contenido,
                      ),
                    )
                  : contenido,
            ),
            if (acciones.isEmpty)
              const SizedBox(height: 16)
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Theme(
                  data: tema.copyWith(
                    outlinedButtonTheme: OutlinedButtonThemeData(
                      style: apretado.merge(tema.outlinedButtonTheme.style),
                    ),
                    filledButtonTheme: FilledButtonThemeData(
                      style: apretado.merge(tema.filledButtonTheme.style),
                    ),
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < acciones.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(child: acciones[i]),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pregunta con dos botones. Devuelve true si toca [accion], false si toca
/// [cancelar] y null si cierra la ventana.
Future<bool?> preguntar(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String accion,
  KipuIcono icono = KipuIcono.ayuda,
  Color? color,
  String cancelar = 'Cancelar',
}) {
  final tono = color ?? KipuColores.morado;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => DialogoKipu(
      icono: icono,
      color: tono,
      titulo: titulo,
      contenido: Text(texto),
      acciones: [
        OutlinedButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancelar, textAlign: TextAlign.center),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: tono),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(accion, textAlign: TextAlign.center),
        ),
      ],
    ),
  );
}

/// Lista corta para elegir una opción; marca la [actual].
Future<T?> elegirOpcion<T>(
  BuildContext context, {
  required KipuIcono icono,
  required Color color,
  required String titulo,
  required List<(T, String)> opciones,
  String? subtitulo,
  T? actual,
}) => showDialog<T>(
  context: context,
  builder: (ctx) => DialogoKipu(
    icono: icono,
    color: color,
    titulo: titulo,
    subtitulo: subtitulo,
    desplaza: false,
    contenido: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        for (final (valor, texto) in opciones)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: valor == actual
                  ? Color.lerp(color, Colors.white, .86)
                  : KipuColores.fondo,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.pop(ctx, valor),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          texto,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: valor == actual
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (valor == actual)
                        KipuIcon(KipuIcono.check, size: 18, color: color),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  ),
);

/// Mensaje de error en una caja roja suave.
class AvisoError extends StatelessWidget {
  final String texto;
  const AvisoError(this.texto, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 6, bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xFFFDECEF),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const KipuIcon(KipuIcono.aviso, size: 20, color: Color(0xFFD0384E)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(color: Color(0xFFB02A3E), fontSize: 13.5),
          ),
        ),
      ],
    ),
  );
}
