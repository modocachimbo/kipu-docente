import 'package:flutter/material.dart';

import '../theme.dart';
import 'kipu_icono.dart';

/// Color de cada sección (menú, títulos de pantalla), como en Telegram.
Color colorSeccion(String titulo) => switch (titulo) {
  'Inicio' => KipuColores.morado,
  'Mis cursos' || 'Cursos' => const Color(0xFF4F7CF5),
  'Colegios' => const Color(0xFF7C6CF2),
  'Asistencia' || 'Estudiantes' => const Color(0xFF22B989),
  'Horario' => const Color(0xFFE8930C),
  'Reportes' || 'Secciones' => const Color(0xFF2BA8D8),
  'Mi diario' => const Color(0xFFE5598F),
  'Planificación' => const Color(0xFF7C6CF2),
  'Evaluación' => const Color(0xFFEB6B3D),
  'Académica' => const Color(0xFFD4A20A),
  'Sincronizar' => const Color(0xFF16A5B8),
  _ => const Color(0xFF7A8099),
};

/// Cuadrito de color con el ícono en blanco y un degradado suave.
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
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(color, Colors.white, .22)!, color],
      ),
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
                style: const TextStyle(
                  color: KipuColores.gris,
                  fontSize: 13,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
