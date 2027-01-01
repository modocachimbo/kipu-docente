import 'dart:convert';

import 'database.dart';
import 'registro.dart' show tituloNombre;

/// Un mismo aviso para las familias de un curso. WhatsApp no deja enviar a
/// muchos a la vez sin una cuenta de empresa: se abre un chat por familia con
/// el mensaje ya escrito. Se guarda en el ajuste `aviso_familias_<cursoId>`.
class AvisoFamilias {
  final String texto;

  /// Estudiantes a cuya familia ya se le abrió el chat.
  final Set<int> enviados;
  const AvisoFamilias({this.texto = '', this.enviados = const {}});

  String aTexto() => jsonEncode({'t': texto, 'e': enviados.toList()});

  factory AvisoFamilias.deTexto(String? t) {
    try {
      final j = jsonDecode(t ?? '{}') as Map;
      return AvisoFamilias(
        texto: j['t'] as String? ?? '',
        enviados: {...(j['e'] as List? ?? const []).cast<int>()},
      );
    } catch (_) {
      return const AvisoFamilias();
    }
  }
}

/// Lo que cambia en cada mensaje.
const marcaFamilia = '{familia}', marcaEstudiante = '{estudiante}';

/// Avisos frecuentes: (botón, cuerpo). Las líneas «• …:» las completa el
/// docente.
const plantillasAviso = <(String, String)>[
  (
    'Reunión',
    'Le invito a la reunión de familias de {curso}.\n• Día: \n• Hora: \n'
        '• Lugar: \n¿Me confirma si puede asistir?',
  ),
  ('Tarea', '{estudiante} tiene una tarea de {curso}.\n• Tarea: \n• Entrega: '),
  (
    'Materiales',
    '{estudiante} necesita traer materiales para {curso}.\n• Materiales: \n'
        '• Para el día: ',
  ),
  (
    'Examen',
    '{estudiante} tendrá un examen de {curso}.\n• Día: \n• Temas: \n'
        'Le agradeceré que le ayude a repasar.',
  ),
  ('Otro aviso', 'Le escribo para avisarle que '),
];

/// El mensaje completo de una plantilla, con saludo y firma.
String textoPlantilla(String cuerpo, String curso, String docente) => [
  'Buen día, $marcaFamilia.',
  cuerpo.replaceAll('{curso}', curso),
  docente.trim().isEmpty ? 'Gracias.' : 'Gracias. ${docente.trim()}',
].join('\n');

/// Datos que la plantilla pide y siguen vacíos («Día», «Hora»).
List<String> faltaCompletar(String texto) => [
  for (final m in RegExp(
    r'^[•-][ \t]*([^:\n]+):[ \t]*$',
    multiLine: true,
  ).allMatches(texto))
    m[1]!.trim(),
];

/// A quién se le escribe: el primer apoderado con celular.
({String nombre, String celular})? contactoDe(Estudiante e) {
  for (final (nombre, tel) in [
    (e.apoderado, e.telefono),
    (e.apoderado2, e.telefono2),
  ]) {
    final d = (tel ?? '').replaceAll(RegExp(r'\D'), '');
    if (d.length >= 9) return (nombre: (nombre ?? '').trim(), celular: d);
  }
  return null;
}

/// El aviso con los nombres de esta familia. Sin nombre del apoderado, el
/// saludo queda en «Buen día.».
String mensajePara(String texto, Estudiante e) {
  final familia = contactoDe(e)?.nombre ?? '';
  return (familia.isEmpty
          ? texto
                .replaceAll(', $marcaFamilia', '')
                .replaceAll(marcaFamilia, 'familia')
          : texto.replaceAll(marcaFamilia, familia))
      .replaceAll(marcaEstudiante, tituloNombre(e.nombres).split(' ').first)
      .trim();
}

extension AvisoFamiliasDb on KipuDb {
  Future<AvisoFamilias> leerAvisoFamilias(int cursoId) async =>
      AvisoFamilias.deTexto(await leerAjuste('aviso_familias_$cursoId'));

  Future<void> guardarAvisoFamilias(int cursoId, AvisoFamilias a) =>
      guardarAjuste('aviso_familias_$cursoId', a.aTexto());
}
