import 'package:flutter/material.dart';

import '../theme.dart';
import 'kipu_icono.dart';

/// Color de cada sección (menú, títulos de pantalla), como en Telegram.
/// Cada sección tiene un color distinto; «Cursos» comparte el de
/// «Mis cursos» porque lleva a esa misma pantalla.
Color colorSeccion(String titulo) => switch (titulo) {
  'Inicio' => KipuColores.morado,
  'Mis cursos' || 'Cursos' => const Color(0xFF2F7BFF),
  'Asistencia' => const Color(0xFF12C27E),
  'Horario' => const Color(0xFFFF9500),
  'Reportes' => const Color(0xFF14AEEF),
  'Mi diario' => const Color(0xFFFF3B7F),
  'Planificación' => const Color(0xFF8B5CF6),
  'Evaluación' => const Color(0xFFFF5E3A),
  'Configuración' => const Color(0xFF5B6B8C),
  'Académica' => const Color(0xFFF5B400),
  'General' => const Color(0xFF8E8E93),
  'Sincronizar' => const Color(0xFF00BFA5),
  'Ayuda' => const Color(0xFFC13BD9),
  'Colegios' => const Color(0xFF7DBA2E),
  'Estudiantes' => const Color(0xFFE5484D),
  'Secciones' => const Color(0xFFB07A4A),
  _ => const Color(0xFF8E8E93),
};

/// Degradado vivo de los íconos, como en Telegram: arriba un poco más claro
/// y saturado, abajo el color algo más profundo (sin mezclar con blanco,
/// que lo apagaba).
LinearGradient degradadoSeccion(Color color) {
  final hsl = HSLColor.fromColor(color);
  final arriba = hsl
      .withSaturation((hsl.saturation + .08).clamp(0.0, 1.0))
      .withLightness((hsl.lightness + .08).clamp(0.0, .72));
  final abajo = hsl.withLightness((hsl.lightness - .05).clamp(0.0, 1.0));
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [arriba.toColor(), abajo.toColor()],
  );
}

/// Cuadrito de color con el ícono en blanco y un degradado vivo.
class Cuadrito extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final double tam;
  final List<BoxShadow>? sombra;

  const Cuadrito(
    this.icono,
    this.color, {
    super.key,
    this.tam = 36,
    this.sombra,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: tam,
    height: tam,
    decoration: BoxDecoration(
      gradient: degradadoSeccion(color),
      borderRadius: BorderRadius.circular(tam * .3),
      boxShadow: sombra,
    ),
    child: Center(
      child: KipuIcon(icono, size: tam * .56, color: Colors.white),
    ),
  );
}

/// Título de pantalla con el cuadrito de su sección, igual que en el menú.
class TituloSeccion extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final KipuIcono icono;
  final bool compacto;

  const TituloSeccion(
    this.titulo,
    this.icono, {
    super.key,
    this.subtitulo,
    this.compacto = false,
  });

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Cuadrito(icono, colorSeccion(titulo), tam: compacto ? 38 : 44),
      const SizedBox(width: 12),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compacto ? 22 : 26,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: KipuColores.tinta,
              ),
            ),
            if (subtitulo != null)
              Text(
                subtitulo!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: KipuColores.gris, fontSize: 13),
              ),
          ],
        ),
      ),
    ],
  );
}

/// Opción de menú ⋮ con su cuadrito de color, igual en toda la app.
/// [peligro] pinta el texto del color (para Eliminar, Borrar…).
PopupMenuItem<T> itemMenu<T>(
  T valor,
  KipuIcono icono,
  String texto,
  Color color, {
  bool peligro = false,
  bool enabled = true,
}) => PopupMenuItem<T>(
  value: valor,
  enabled: enabled,
  child: Row(
    children: [
      Cuadrito(icono, color, tam: 28),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          texto,
          style: TextStyle(
            color: peligro ? color : KipuColores.tinta,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    ],
  ),
);

/// Colores de las acciones de menú más comunes.
abstract final class ColorAccion {
  static const editar = Color(0xFF4F5BD5);
  static const agregar = Color(0xFF12A58C);
  static const pdf = Color(0xFFE5566B);
  static const excel = Color(0xFF1D9A5B);
  static const copiar = Color(0xFF3B8FE0);
  static const mover = Color(0xFFF39C12);
  static const borrar = Color(0xFFE5566B);
  static const subir = Color(0xFF7B61FF);
}
