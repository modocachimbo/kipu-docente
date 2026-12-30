import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/legal.dart' show correoContacto;
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/ventana.dart';
import 'shell.dart' show irASeccion;

/// Ícono, sección a la que lleva, título y explicación.
const _temas = [
  (
    KipuIcono.cursos,
    'Mis cursos',
    'Empieza en Mis cursos',
    'Crea tu colegio, sus cursos y secciones, y agrega a tus estudiantes a '
        'mano o pegando la lista.',
  ),
  (
    KipuIcono.estrella,
    'Académica',
    'Configura tu año',
    'Pon las fechas del año y de los periodos, y elige tu escala de notas.',
  ),
  (
    KipuIcono.asistencia,
    'Asistencia',
    'Toma asistencia',
    'Marca presente, tarde o falta con un toque, y descarga el PDF o Excel.',
  ),
  (
    KipuIcono.notas,
    'Evaluación',
    'Evalúa con instrumentos',
    'Crea rúbricas y listas de cotejo. Para poner notas abre el registro de '
        'tu curso y agrega columnas con el botón +.',
  ),
  (
    KipuIcono.horario,
    'Horario',
    'Arma tu horario',
    'Pon tus clases por colegio y el Inicio te mostrará la próxima.',
  ),
  (
    KipuIcono.planificacion,
    'Planificación',
    'Planifica tus clases',
    'Prepara tus unidades y sesiones, y descárgalas para entregarlas.',
  ),
  (
    KipuIcono.reportes,
    'Reportes',
    'Revisa tus reportes',
    'Mira el resumen por curso y periodo, y quién necesita apoyo.',
  ),
  (
    KipuIcono.copia,
    'Sincronizar',
    'Cuida tus datos',
    'Kipu guarda todo en este equipo y funciona sin internet. Haz copias '
        'para no perder nada.',
  ),
];

/// Guía corta desde «Ayuda» del menú: cada tema abre su sección, y abajo
/// está el correo de soporte.
Future<void> mostrarAyuda(BuildContext context) => ventanaCentrada<void>(
  context: context,
  ancho: 520,
  builder: (ctx) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Cuadrito(KipuIcono.ayuda, colorSeccion('Ayuda'), tam: 42),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ayuda',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Toca un tema para ir a esa pantalla.',
                      style: TextStyle(fontSize: 13, color: KipuColores.gris),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final (icono, seccion, titulo, texto) in _temas)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.of(ctx).popUntil((r) => r.isFirst);
              irASeccion(seccion);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  Cuadrito(icono, colorSeccion(seccion), tam: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          texto,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.3,
                            color: KipuColores.gris,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const KipuIcon(
                    KipuIcono.derecha,
                    size: 16,
                    color: KipuColores.gris,
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        const _Soporte(),
      ],
    ),
  ),
);

class _Soporte extends StatefulWidget {
  const _Soporte();

  @override
  State<_Soporte> createState() => _SoporteState();
}

class _SoporteState extends State<_Soporte> {
  bool _copiado = false;

  Future<void> _copiar() async {
    try {
      await Clipboard.setData(const ClipboardData(text: correoContacto));
      if (mounted) setState(() => _copiado = true);
    } catch (_) {
      // El navegador puede negar el permiso para copiar.
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('No se pudo copiar. Escríbenos a $correoContacto'),
          ),
        );
    }
  }

  /// Abre el correo; si el equipo no tiene ninguno, copia la dirección.
  Future<void> _escribir() async {
    var abrio = false;
    try {
      abrio = await launchUrl(
        Uri.parse(
          'mailto:$correoContacto?subject=Ayuda%20con%20Kipu%20Docente',
        ),
      );
    } catch (_) {}
    if (!abrio) await _copiar();
  }

  Widget _boton(KipuIcono icono, String texto, Color color, VoidCallback f) =>
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                KipuIcon(icono, size: 17, color: color),
                const SizedBox(width: 8),
                Text(
                  texto,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final color = colorSeccion('Ayuda');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Color.lerp(color, Colors.white, .9),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '¿No encuentras la respuesta?',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const Text(
            'Escríbenos a $correoContacto',
            style: TextStyle(fontSize: 13, color: KipuColores.gris),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _boton(KipuIcono.enviar, 'Escribir', color, _escribir),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _boton(
                  _copiado ? KipuIcono.check : KipuIcono.copiar,
                  _copiado ? 'Copiado' : 'Copiar correo',
                  color,
                  _copiar,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
