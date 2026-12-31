import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;

import 'cneb.dart';
import 'database.dart';
import 'paises.dart';
import 'registro_cneb.dart';

/// Modelos de conclusión descriptiva: cuatro por nivel de logro (AD, A, B, C)
/// para cada competencia. El docente elige uno y lo cambia como quiera.

/// Frases de una competencia con las que se arman los modelos.
///
/// [hace] y [base] van en presente («resuelve…»); las demás, en infinitivo.
class _Frases {
  /// Lo que logra quien alcanzó lo esperado.
  final String hace;

  /// Lo que ya hace quien está en proceso o en inicio.
  final String base;

  /// Lo que le falta.
  final String falta;

  /// Un paso más, para quien ya lo logró.
  final String reto;

  /// Qué puede hacer la familia.
  final String casa;
  const _Frases(this.hace, this.base, this.falta, this.reto, this.casa);
}

/// Los modelos de una competencia para un nivel de logro. Vacío si no hay
/// nivel o la competencia no es del CNEB.
List<String> modelosConclusion({
  required Competencia comp,
  required String nivelEducativo,
  required Escala escala,
  required String? logro,
  required Estudiante estudiante,
}) {
  final i = indiceNivel(logro, escala);
  final f =
      (nivelEducativo == 'Inicial' ? _inicial[comp.id] : null) ??
      _frases[comp.id];
  if (i < 0 || i > 3 || f == null) return const [];
  final n = _primerNombre(estudiante.nombres);
  return switch (i) {
    0 => [
      '$n ${f.hace} con seguridad y autonomía. Su desempeño supera lo '
          'esperado para el periodo. Como reto, puede ${f.reto}.',
      '$n muestra un logro destacado: ${f.hace}. Para seguir avanzando, le '
          'conviene ${f.reto}.',
      'Durante el periodo, $n ${f.hace}, incluso en situaciones nuevas. Se le '
          'anima a ${f.reto}.',
      '$n ${f.hace} con mucha soltura. Felicitamos su esfuerzo. En casa '
          'pueden acompañar su avance al ${f.casa}.',
    ],
    1 => [
      '$n ${f.hace}, según lo esperado para el periodo. El siguiente paso es '
          '${f.reto}.',
      '$n alcanzó el logro esperado: ${f.hace}. Puede mejorar todavía más al '
          '${f.falta} con mayor autonomía.',
      'En la mayoría de sus trabajos, $n ${f.hace}. Para llegar al nivel '
          'destacado, le ayudará ${f.reto}.',
      '$n ${f.hace}. Para afianzar lo aprendido, se recomienda a la familia '
          '${f.casa}.',
    ],
    2 => [
      '$n está cerca de lograr lo esperado: ${f.base}, pero todavía necesita '
          'acompañamiento para ${f.falta}.',
      '$n ${f.base}. Le falta ${f.falta}. Le ayudará ${f.casa}.',
      'Durante el periodo, $n mostró avances: ${f.base}. Con práctica y apoyo '
          'del docente podrá ${f.falta}.',
      '$n ${f.base}, aunque aún le cuesta ${f.falta}. Se sugiere a la familia '
          '${f.casa}.',
    ],
    _ => [
      '$n está empezando a desarrollar esta competencia. Con ayuda, '
          '${f.base}. Necesita apoyo constante para ${f.falta}.',
      '$n muestra dificultades para ${f.falta}. Con acompañamiento del '
          'docente, ${f.base}. Se recomienda ${f.casa}.',
      'Por ahora, $n ${f.base} solo con ayuda. En clase trabajaremos con '
          'ejemplos sencillos y paso a paso para ${f.falta}.',
      '$n necesita más tiempo y apoyo para ${f.falta}. Pedimos a la familia '
          '${f.casa}, además de conversar con el docente sobre sus avances.',
    ],
  };
}

/// Lo que le falta a quien está en proceso o en inicio, en infinitivo.
String faltaDe(String competencia, String nivelEducativo) =>
    ((nivelEducativo == 'Inicial' ? _inicial[competencia] : null) ??
            _frases[competencia])
        ?.falta ??
    'mostrar avances en esta competencia';

/// «LUCÍA ELENA» → «Lucía».
String _primerNombre(String nombres) {
  final n = nombres.trim().split(RegExp(r'\s+')).first;
  if (n.isEmpty) return 'El estudiante';
  return n[0].toUpperCase() + n.substring(1).toLowerCase();
}

const _frases = <String, _Frases>{
  'identidad': _Frases(
    'reconoce sus cualidades, regula sus emociones y explica sus decisiones con razones',
    'reconoce algunas de sus cualidades y emociones',
    'regular sus emociones y explicar por qué actúa de una manera',
    'reflexionar sobre cómo sus decisiones afectan a los demás',
    'conversar cada día sobre cómo se sintió y qué decidió',
  ),
  'motricidad': _Frases(
    'coordina sus movimientos y se expresa con su cuerpo en distintas actividades',
    'realiza movimientos básicos en juegos y ejercicios conocidos',
    'coordinar sus movimientos y mantener el equilibrio en actividades nuevas',
    'crear secuencias de movimientos y adaptarlas a su grupo',
    'jugar al aire libre y practicar ejercicios de coordinación',
  ),
  'saludable': _Frases(
    'explica cómo el ejercicio, la alimentación y la higiene cuidan su salud, y lo pone en práctica',
    'reconoce algunos hábitos que cuidan su salud',
    'practicar esos hábitos con constancia y explicar para qué sirven',
    'elaborar un plan personal de actividad física y alimentación',
    'mantener horarios de sueño, comida saludable y actividad física',
  ),
  'sociomotriz': _Frases(
    'juega en equipo respetando las reglas y propone estrategias para lograr la meta',
    'participa en juegos de equipo y conoce las reglas principales',
    'coordinar con su equipo y respetar los acuerdos durante el juego',
    'proponer nuevas tácticas y adaptar las reglas para que todos participen',
    'participar en juegos y deportes con otras personas',
  ),
  'aprecia': _Frases(
    'describe manifestaciones artísticas, las relaciona con su contexto y opina con argumentos',
    'describe lo que ve u oye en una obra artística',
    'relacionar la obra con su contexto y explicar lo que le transmite',
    'comparar obras de distintas culturas y sustentar su opinión',
    'visitar o ver juntos muestras de arte, música y danza, y comentarlas',
  ),
  'crea': _Frases(
    'desarrolla proyectos artísticos, prueba materiales y técnicas y explica su proceso',
    'explora materiales y técnicas artísticas conocidas',
    'planificar su proyecto y explicar las decisiones que tomó',
    'combinar lenguajes artísticos y mejorar su obra con lo que otros comentan',
    'tener un espacio y materiales sencillos para crear, y conversar sobre sus obras',
  ),
  'oral': _Frases(
    'expresa sus ideas con claridad y orden, escucha y responde de forma pertinente',
    'expresa ideas sencillas sobre temas conocidos',
    'ordenar sus ideas, usar un vocabulario variado y sustentar su opinión',
    'participar en debates y adaptar su lenguaje a cada público',
    'conversar sobre noticias y experiencias, escuchando con atención',
  ),
  'lee': _Frases(
    'ubica información en los textos, deduce ideas y opina sobre lo que lee',
    'ubica información que aparece de forma directa en el texto',
    'deducir la idea principal y opinar con razones sobre lo leído',
    'comparar textos distintos sobre un mismo tema y evaluar sus ideas',
    'leer juntos unos minutos cada día y conversar sobre lo leído',
  ),
  'escribe': _Frases(
    'escribe textos adecuados a su propósito, con ideas ordenadas y buena ortografía',
    'escribe textos breves sobre temas que conoce',
    'ordenar sus ideas, usar conectores y revisar la ortografía',
    'escribir textos de distinto tipo y mejorarlos después de revisarlos',
    'escribir notas, cartas o un diario y releerlos para corregirlos',
  ),
  'oral-l2': _Frases(
    'se comunica en castellano con ideas claras y responde a lo que le preguntan',
    'comprende y usa frases cotidianas en castellano',
    'expresar ideas completas en castellano y ampliar su vocabulario',
    'exponer un tema en castellano y responder preguntas',
    'conversar en castellano y también en su lengua materna sobre su día',
  ),
  'lee-l2': _Frases(
    'comprende textos en castellano, deduce su sentido y opina sobre ellos',
    'reconoce palabras y datos en textos breves en castellano',
    'deducir el significado de palabras nuevas y la idea principal',
    'leer textos más largos en castellano y comentarlos',
    'leer juntos textos cortos en castellano y conversar sobre ellos',
  ),
  'escribe-l2': _Frases(
    'escribe en castellano textos claros, ordenados y adecuados a su propósito',
    'escribe palabras y oraciones cortas en castellano',
    'unir sus ideas en párrafos y cuidar la ortografía en castellano',
    'escribir textos de distinto tipo en castellano y revisarlos',
    'escribir mensajes cortos en castellano y revisarlos juntos',
  ),
  'oral-ing': _Frases(
    'se comunica en inglés sobre temas conocidos con pronunciación comprensible',
    'comprende y usa saludos y frases básicas en inglés',
    'responder con oraciones completas y mejorar su pronunciación en inglés',
    'mantener conversaciones más largas en inglés sobre temas nuevos',
    'escuchar canciones o videos cortos en inglés y repetir las frases',
  ),
  'lee-ing': _Frases(
    'comprende textos en inglés, ubica información y deduce su sentido',
    'reconoce palabras y frases conocidas en textos cortos en inglés',
    'ubicar información y deducir el significado de palabras nuevas en inglés',
    'leer textos más largos en inglés y opinar sobre ellos',
    'leer textos cortos en inglés y anotar las palabras nuevas',
  ),
  'escribe-ing': _Frases(
    'escribe en inglés textos claros con el vocabulario y la gramática trabajados',
    'escribe palabras y oraciones sencillas en inglés',
    'escribir oraciones completas y unirlas en un párrafo en inglés',
    'escribir textos más largos en inglés con conectores variados',
    'escribir mensajes cortos en inglés y revisar las palabras nuevas',
  ),
  'convive': _Frases(
    'se relaciona con respeto, cumple los acuerdos y propone soluciones a los conflictos',
    'conoce los acuerdos de convivencia y cumple algunos',
    'cumplir los acuerdos por iniciativa propia y dialogar ante un conflicto',
    'organizar con otros una acción que beneficie a su comunidad',
    'acordar normas y responsabilidades en el hogar y cumplirlas',
  ),
  'historia': _Frases(
    'explica hechos históricos con sus causas y consecuencias, usando varias fuentes',
    'identifica personajes, fechas y hechos históricos importantes',
    'ordenar los hechos en el tiempo y explicar sus causas y consecuencias',
    'contrastar fuentes con distintas versiones de un mismo hecho',
    'conversar sobre la historia de la familia y de la localidad',
  ),
  'ambiente': _Frases(
    'explica cómo se relacionan las personas y el ambiente, y propone acciones para cuidarlo',
    'reconoce elementos naturales y sociales de su espacio',
    'usar mapas y otras fuentes para explicar los problemas del ambiente',
    'proponer y evaluar un plan para reducir un riesgo de su localidad',
    'ahorrar agua y energía, separar residuos y conversar sobre su importancia',
  ),
  'economia': _Frases(
    'explica cómo funciona la economía y toma decisiones responsables con sus recursos',
    'reconoce la diferencia entre necesidades y deseos',
    'planificar gastos y explicar cómo una decisión afecta su economía',
    'elaborar un presupuesto y comparar opciones de ahorro o consumo',
    'preparar juntos una lista de gastos y una meta de ahorro',
  ),
  'indaga': _Frases(
    'plantea preguntas, registra datos y saca conclusiones a partir de lo que investigó',
    'plantea preguntas sencillas y sigue los pasos de una experiencia',
    'registrar sus datos con orden y usarlos para sacar conclusiones',
    'diseñar su propia investigación y evaluar sus resultados',
    'observar hechos del entorno, hacerse preguntas y anotar lo que descubre',
  ),
  'explica': _Frases(
    'explica fenómenos de la naturaleza con conocimientos científicos y da ejemplos',
    'reconoce las ideas principales del tema',
    'explicar esas ideas con sus palabras y relacionarlas con la vida diaria',
    'sustentar con evidencias su posición sobre un tema de ciencia y tecnología',
    'comentar noticias o videos de ciencia y pedirle que los explique',
  ),
  'disena': _Frases(
    'diseña y construye soluciones a un problema, las prueba y explica cómo funcionan',
    'identifica un problema y propone una idea para resolverlo',
    'justificar los materiales que elige y probar si su solución funciona',
    'mejorar su prototipo con los resultados de sus pruebas',
    'construir o reparar objetos sencillos y conversar sobre cómo funcionan',
  ),
  'cantidad': _Frases(
    'resuelve problemas con números y operaciones, y explica cómo llegó al resultado',
    'reconoce los datos del problema y realiza operaciones conocidas',
    'elegir la operación adecuada y comprobar su resultado',
    'crear sus propios problemas y resolverlos de más de una forma',
    'practicar con compras, vueltos y medidas de la vida diaria',
  ),
  'regularidad': _Frases(
    'reconoce patrones y relaciones, los expresa en forma matemática y halla valores desconocidos',
    'reconoce patrones y equivalencias sencillas',
    'expresar la relación con símbolos, tablas o gráficos y hallar el valor que falta',
    'explicar la regla general y usarla en situaciones nuevas',
    'buscar patrones en precios, recorridos y juegos, y explicar la regla',
  ),
  'forma': _Frases(
    'usa las propiedades de las figuras, mide y ubica objetos para resolver problemas',
    'reconoce figuras, cuerpos y medidas básicas',
    'usar las propiedades de las figuras para calcular y justificar sus respuestas',
    'modelar objetos reales y comprobar propiedades geométricas',
    'medir espacios y objetos, e interpretar planos o recorridos',
  ),
  'datos': _Frases(
    'organiza datos en tablas y gráficos, los interpreta y saca conclusiones',
    'lee datos sencillos en tablas y gráficos',
    'elegir el gráfico adecuado y explicar qué significan los datos',
    'realizar su propia encuesta y sustentar conclusiones con los resultados',
    'comentar gráficos de noticias y registrar datos de la familia',
  ),
  'emprende': _Frases(
    'desarrolla con su equipo un proyecto que responde a una necesidad y evalúa sus resultados',
    'identifica una necesidad y propone ideas para un proyecto',
    'organizar tareas, aplicar técnicas y cumplir su parte en el equipo',
    'mejorar su propuesta con la opinión de los usuarios y calcular sus costos',
    'conversar sobre negocios de la localidad y las necesidades que atienden',
  ),
  'fe-identidad': _Frases(
    'reconoce el valor de cada persona como hija de Dios y lo expresa en su trato con los demás',
    'reconoce algunas enseñanzas de la fe',
    'relacionar esas enseñanzas con sus actitudes de cada día',
    'explicar con ejemplos cómo la fe orienta sus decisiones',
    'conversar sobre los valores de la familia y practicarlos juntos',
  ),
  'fe-encuentro': _Frases(
    'practica valores como la solidaridad y el servicio, y los relaciona con su fe',
    'participa en momentos de reflexión y reconoce valores cristianos',
    'poner en práctica esos valores con acciones concretas',
    'organizar una acción solidaria en su escuela o comunidad',
    'participar juntos en acciones de ayuda a otras personas',
  ),
  'tic': _Frases(
    'busca información confiable y crea trabajos digitales de forma responsable y segura',
    'usa herramientas digitales conocidas',
    'comprobar si la información es confiable y organizar sus archivos',
    'crear productos digitales en varios formatos y citar sus fuentes',
    'acordar horarios de uso y revisar juntos qué páginas visita',
  ),
  'autonomo': _Frases(
    'se propone metas, organiza su tiempo y revisa sus avances para mejorar',
    'reconoce lo que debe aprender y cumple tareas sencillas',
    'organizar su tiempo y cumplir sus tareas por iniciativa propia',
    'evaluar qué estrategias le funcionan mejor y explicar por qué',
    'preparar un horario de estudio y revisarlo cada semana',
  ),
};

/// En Inicial las frases hablan de juego, exploración y apoyo del adulto.
const _inicial = <String, _Frases>{
  'identidad': _Frases(
    'dice lo que le gusta, reconoce sus emociones y realiza sus rutinas de cuidado por su cuenta',
    'dice lo que le gusta y nombra algunas emociones',
    'expresar lo que siente con palabras y realizar sus rutinas con menos ayuda',
    'contar por qué se siente así y ayudar a otros en las rutinas',
    'nombrar juntos las emociones y dejar que se vista y se asee sin ayuda',
  ),
  'convive': _Frases(
    'juega con otros niños, comparte los materiales y respeta los acuerdos del aula',
    'juega cerca de otros niños y conoce algunos acuerdos',
    'esperar su turno, compartir y pedir las cosas con palabras',
    'proponer acuerdos para el juego y ayudar a cumplirlos',
    'jugar juntos con turnos y darle una tarea sencilla del hogar',
  ),
  'fe-identidad': _Frases(
    'expresa cariño y agradecimiento, y reconoce el amor de Dios en lo que le rodea',
    'participa en momentos de agradecimiento con el grupo',
    'expresar con sus palabras o dibujos a quién agradece y por qué',
    'realizar pequeños gestos de ayuda por iniciativa propia',
    'agradecer juntos al final del día y practicar gestos de cariño',
  ),
  'motricidad': _Frases(
    'corre, salta y trepa con seguridad, y coordina sus manos al dibujar y construir',
    'corre y salta con confianza en espacios conocidos',
    'mantener el equilibrio y coordinar mejor sus manos y sus ojos',
    'crear juegos de movimiento y circuitos con sus compañeros',
    'jugar al aire libre, ensartar, modelar y recortar con acompañamiento',
  ),
  'oral': _Frases(
    'cuenta lo que vive, escucha y responde de acuerdo con lo que se conversa',
    'expresa lo que necesita con palabras y gestos',
    'contar una experiencia en orden y escuchar mientras otros hablan',
    'narrar cuentos conocidos y hacer preguntas sobre ellos',
    'conversar durante las comidas y pedirle que cuente su día',
  ),
  'lee': _Frases(
    'comenta los cuentos, describe las imágenes y dice de qué cree que tratarán',
    'observa las imágenes y nombra a los personajes',
    'decir qué pasó en el cuento y qué parte le gustó',
    'inventar otro final y explicar por qué lo cambió',
    'leerle un cuento cada noche y conversar sobre los dibujos',
  ),
  'escribe': _Frases(
    'escribe a su manera para comunicar algo y cuenta lo que quiso decir',
    'hace trazos y dibujos para expresar sus ideas',
    'contar qué quiso escribir y reconocer las letras de su nombre',
    'escribir su nombre y mensajes cortos a su manera',
    'darle papel y colores para escribir listas, tarjetas y su nombre',
  ),
  'crea': _Frases(
    'dibuja, modela, canta y baila con libertad, y cuenta lo que creó',
    'explora colores, sonidos y movimientos',
    'elegir sus materiales y contar qué quiso representar',
    'combinar materiales y proponer una obra con el grupo',
    'cantar, bailar y dibujar juntos, y colocar sus obras en un lugar visible',
  ),
  'oral-l2': _Frases(
    'comprende y usa frases cortas en castellano en juegos y canciones',
    'reconoce algunas palabras en castellano',
    'usar frases cortas en castellano para pedir y responder',
    'participar en conversaciones cortas en castellano',
    'cantar y jugar en castellano sin dejar su lengua materna',
  ),
  'cantidad': _Frases(
    'agrupa, compara y cuenta objetos en sus juegos, y explica cómo lo hizo',
    'agrupa objetos parecidos y cuenta algunos',
    'contar sin saltarse objetos y decir dónde hay más o menos',
    'resolver problemas cortos de juntar, agregar o quitar con material',
    'contar platos, frutas o escalones y comparar cantidades',
  ),
  'forma': _Frases(
    'reconoce formas, compara tamaños y dice dónde están los objetos',
    'reconoce algunas formas en los objetos',
    'usar palabras como arriba, abajo, cerca y lejos para ubicar objetos',
    'construir con bloques y dibujar recorridos sencillos',
    'buscar formas en casa y jugar a esconder y encontrar objetos',
  ),
  'indaga': _Frases(
    'hace preguntas, explora con sus sentidos y cuenta lo que descubrió',
    'observa con curiosidad objetos, plantas y animales',
    'decir qué cree que pasará y contar lo que observó',
    'probar sus ideas y registrar con dibujos lo que descubre',
    'observar juntos plantas, insectos o el clima y conversar sobre los cambios',
  ),
  'tic': _Frases(
    'explora aparatos digitales con cuidado y cuenta lo que hizo con ellos',
    'reconoce para qué sirven algunos aparatos digitales',
    'usar los aparatos por turnos y contar lo que hizo',
    'tomar fotos o grabar su voz para contar una historia',
    'usar los aparatos juntos, por poco tiempo y conversando',
  ),
  'autonomo': _Frases(
    'dice qué quiere hacer, busca sus materiales y cuenta cómo lo logró',
    'elige una actividad que le gusta',
    'terminar lo que empezó y contar qué le resultó difícil',
    'planear su juego y probar otra forma cuando algo no le sale',
    'preguntarle qué quiere hacer, qué necesita y cómo le fue',
  ),
};

// ───────────────────── Modelos del docente ─────────────────────

/// Un modelo escrito o subido por el docente.
class ModeloPropio {
  /// 0 = AD, 1 = A, 2 = B, 3 = C.
  final int nivel;

  /// Id de la competencia; vacío: sirve para todas.
  final String competencia;

  /// Con `{nombre}` donde va el nombre del estudiante.
  final String texto;
  const ModeloPropio(this.nivel, this.competencia, this.texto);

  String para(Estudiante e) => texto.replaceAll(
    RegExp(r'\{\s*nombre\s*\}', caseSensitive: false),
    _primerNombre(e.nombres),
  );

  @override
  bool operator ==(Object other) =>
      other is ModeloPropio &&
      other.nivel == nivel &&
      other.competencia == competencia &&
      other.texto == texto;

  @override
  int get hashCode => Object.hash(nivel, competencia, texto);
}

/// Cambia el nombre del estudiante por `{nombre}`, para que el modelo sirva
/// para los demás.
String quitarNombre(String texto, Estudiante e) {
  if (e.nombres.trim().isEmpty) return texto.trim();
  final n = RegExp.escape(_primerNombre(e.nombres));
  return texto.trim().replaceAll(
    RegExp('(?<![\\p{L}])$n(?![\\p{L}])', caseSensitive: false, unicode: true),
    '{nombre}',
  );
}

const claveModelosPropios = 'modelos_conclusion';

extension ModelosConclusionDb on KipuDb {
  Future<List<ModeloPropio>> leerModelosPropios() async {
    try {
      final l = jsonDecode(await leerAjuste(claveModelosPropios) ?? '[]');
      return [
        for (final m in l as List)
          ModeloPropio(m['n'] as int, m['c'] as String, m['t'] as String),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> guardarModelosPropios(List<ModeloPropio> l) => guardarAjuste(
    claveModelosPropios,
    jsonEncode([
      for (final m in l) {'n': m.nivel, 'c': m.competencia, 't': m.texto},
    ]),
  );
}

// ───────────────────── Plantilla de Excel ─────────────────────

const _letrasNivel = ['AD', 'A', 'B', 'C'];
const _titulos = ['NIVEL', 'COMPETENCIA', 'DESCRIPCIÓN'];

/// Plantilla para llenar: una fila por nivel y competencia, y otra hoja con
/// las indicaciones.
Uint8List plantillaConclusiones(List<Competencia> comps) {
  final x = xl.Excel.createExcel();
  x.rename(x.getDefaultSheet()!, 'Descripciones');
  final hoja = x['Descripciones'];
  hoja.appendRow([for (final t in _titulos) xl.TextCellValue(t)]);
  for (final c in comps) {
    for (final l in _letrasNivel) {
      hoja.appendRow([xl.TextCellValue(l), xl.TextCellValue(c.nombre)]);
    }
  }
  final negrita = xl.CellStyle(bold: true);
  for (var i = 0; i < 3; i++) {
    hoja
            .cell(xl.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0))
            .cellStyle =
        negrita;
    hoja.setColumnWidth(i, const [10.0, 60.0, 110.0][i]);
  }
  final ayuda = x['Cómo llenarla'];
  for (final t in [
    'Escribe tus textos en la columna DESCRIPCIÓN de la primera hoja.',
    'NIVEL: AD, A, B o C.',
    'COMPETENCIA: déjala vacía si el texto sirve para todas.',
    'Puedes repetir filas para tener varios modelos del mismo nivel.',
    'Escribe {nombre} donde quieras que salga el nombre del estudiante.',
    'Máximo $maxConclusion caracteres por descripción. Las filas vacías no se suben.',
    'Ejemplo: {nombre} resuelve problemas con autonomía. Se recomienda seguir practicando en casa.',
  ]) {
    ayuda.appendRow([xl.TextCellValue(t)]);
  }
  ayuda.setColumnWidth(0, 100);
  return Uint8List.fromList(x.encode()!);
}

/// Lo que se leyó de un Excel de descripciones.
typedef LecturaModelos = ({
  List<ModeloPropio> modelos,
  int sinNivel,
  int sinCompetencia,
  int largos,
});

String _llano(String s) {
  const de = 'áéíóúüñ', a = 'aeiouun';
  var r = s.toLowerCase();
  for (var i = 0; i < de.length; i++) {
    r = r.replaceAll(de[i], a[i]);
  }
  return r.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

int _nivelDe(String s) => switch (_llano(s)) {
  'ad' || 'logro destacado' || 'destacado' => 0,
  'a' || 'logro esperado' || 'esperado' || 'logrado' => 1,
  'b' || 'en proceso' || 'proceso' => 2,
  'c' || 'en inicio' || 'inicio' => 3,
  _ => -1,
};

/// Lee la plantilla llena. Busca las columnas por su título, así que también
/// sirve un Excel propio con otras columnas u otro orden.
LecturaModelos leerConclusiones(List<int> bytes) {
  final x = xl.Excel.decodeBytes(bytes);
  final hoja =
      x.tables['Descripciones'] ??
      x.tables.values.where((t) => t.rows.isNotEmpty).firstOrNull;
  var cNivel = 0, cComp = 1, cTexto = 2;
  var sinNivel = 0, sinComp = 0, largos = 0;
  final r = <ModeloPropio>{};
  for (final fila in hoja?.rows ?? const <List<xl.Data?>>[]) {
    String celda(int i) => i < 0 || i >= fila.length
        ? ''
        : (fila[i]?.value?.toString() ?? '').trim();
    final titulos = [for (var i = 0; i < fila.length; i++) _llano(celda(i))];
    int columna(List<String> nombres) =>
        titulos.indexWhere((t) => nombres.any(t.startsWith));
    final n = titulos.indexWhere(
      (t) => t == 'nivel' || t == 'nota' || t == 'nivel de logro',
    );
    final d = columna(['descripcion', 'conclusion', 'texto']);
    if (n >= 0 && d >= 0) {
      (cNivel, cComp, cTexto) = (n, columna(['competencia']), d);
      continue;
    }
    final texto = celda(cTexto).replaceAll(RegExp(r'\s+'), ' ');
    if (texto.isEmpty) continue;
    final nivel = _nivelDe(celda(cNivel));
    if (nivel < 0) {
      sinNivel++;
      continue;
    }
    if (texto.length > maxConclusion) {
      largos++;
      continue;
    }
    final nombre = _llano(celda(cComp));
    var comp = '';
    if (nombre.isNotEmpty) {
      final c = competenciasCneb
          .where((c) => _llano(c.nombre) == nombre || _llano(c.corto) == nombre)
          .firstOrNull;
      if (c == null) {
        sinComp++;
        continue;
      }
      comp = c.id;
    }
    r.add(ModeloPropio(nivel, comp, texto));
  }
  return (
    modelos: r.toList(),
    sinNivel: sinNivel,
    sinCompetencia: sinComp,
    largos: largos,
  );
}
