import 'dart:convert';

import 'cneb.dart';
import 'database.dart';
import 'modelos_conclusion.dart' show faltaDe;
import 'paises.dart';
import 'registro_cneb.dart';

/// Plan de refuerzo: grupos de estudiantes que necesitan reforzar lo mismo,
/// con una meta y actividades que el docente puede cambiar.

/// Un estudiante del grupo y la nota por la que está.
class EnRefuerzo {
  final Estudiante estudiante;
  final String valor;

  /// En inicio (C o desaprobado); si no, en proceso (B).
  final bool inicio;
  const EnRefuerzo(this.estudiante, this.valor, {required this.inicio});
}

class GrupoRefuerzo {
  /// Id de la competencia o `col_<id>` de la evaluación (registro libre).
  final String id;

  /// «C2» o el código de la columna.
  final String codigo;
  final String titulo;
  final List<EnRefuerzo> estudiantes;
  final String meta;
  final List<String> actividades;
  const GrupoRefuerzo({
    required this.id,
    required this.codigo,
    required this.titulo,
    required this.estudiantes,
    required this.meta,
    required this.actividades,
  });
}

/// Nivel que cuenta para el refuerzo: 0 no necesita, 1 en proceso, 2 en inicio.
int _necesita(String? valor, Escala escala) {
  if (valor == null || valor.isEmpty) return 0;
  if (enInicio(valor, escala)) return 2;
  // «En proceso» es el penúltimo nivel, si la escala tiene más de dos.
  final n = escala.valores.length;
  return n > 2 && indiceNivel(valor, escala) == n - 2 ? 1 : 0;
}

/// Grupos por competencia. [nivel] da el nivel de logro puesto o, si aún no
/// hay, el que Kipu sugiere.
List<GrupoRefuerzo> gruposPorCompetencia({
  required List<Competencia> competencias,
  required Map<String, String> codigos,
  required String nivelEducativo,
  required List<Estudiante> estudiantes,
  required Escala escala,
  required String? Function(Competencia, Estudiante) nivel,
}) => _conEstudiantes([
  for (final c in competencias)
    GrupoRefuerzo(
      id: c.id,
      codigo: codigos[c.id] ?? '',
      titulo: c.nombre,
      estudiantes: _los(estudiantes, escala, (e) => nivel(c, e)),
      meta: metaRefuerzo(c.id, nivelEducativo),
      actividades: actividadesRefuerzo(c.id, nivelEducativo),
    ),
]);

/// Lo que se espera al terminar, dicho sin depender de otra frase.
String metaRefuerzo(String competencia, String nivelEducativo) {
  final podra = switch (competencia) {
    'saludable' =>
      'practicar hábitos saludables con constancia y explicar para qué sirven',
    'explica' =>
      'explicar las ideas principales del tema con sus palabras y '
          'relacionarlas con la vida diaria',
    'fe-identidad' when nivelEducativo != 'Inicial' =>
      'relacionar las enseñanzas de su fe con sus actitudes de cada día',
    'fe-encuentro' =>
      'poner en práctica los valores de su fe con acciones concretas',
    _ => faltaDe(competencia, nivelEducativo),
  };
  return 'Al terminar, cada estudiante podrá $podra.';
}

/// Grupos por evaluación, para el registro libre.
List<GrupoRefuerzo> gruposPorEvaluacion({
  required List<RegistroColumna> columnas,
  required List<Estudiante> estudiantes,
  required Escala? Function(RegistroColumna) escalaDe,
  required String? Function(RegistroColumna, Estudiante) nota,
}) => _conEstudiantes([
  for (final c in columnas)
    if (escalaDe(c) case final escala?)
      GrupoRefuerzo(
        id: 'col_${c.id}',
        codigo: c.codigo,
        titulo: (c.tema ?? '').isEmpty ? 'Evaluación ${c.codigo}' : c.tema!,
        estudiantes: _los(estudiantes, escala, (e) => nota(c, e)),
        meta:
            'Al terminar, cada estudiante podrá resolver una práctica corta '
            '${(c.tema ?? '').isEmpty ? '' : 'sobre «${c.tema}» '}'
            'y explicar cómo lo hizo.',
        actividades: const [
          'Repasar las ideas principales con ejemplos resueltos paso a paso.',
          'Resolver en pareja ejercicios parecidos a los de la evaluación.',
          'Corregir juntos los errores y tomar una práctica corta al final.',
        ],
      ),
]);

List<EnRefuerzo> _los(
  List<Estudiante> l,
  Escala escala,
  String? Function(Estudiante) valor,
) {
  final r = [
    for (final e in l)
      if (valor(e) case final v? when _necesita(v, escala) > 0)
        EnRefuerzo(e, v, inicio: _necesita(v, escala) == 2),
  ];
  // Primero quienes están en inicio, sin perder el orden de lista.
  return [...r.where((x) => x.inicio), ...r.where((x) => !x.inicio)];
}

List<GrupoRefuerzo> _conEstudiantes(List<GrupoRefuerzo> l) => [
  for (final g in l)
    if (g.estudiantes.isNotEmpty) g,
];

// ───────────────────────── Lo que cambia el docente ─────────────────────────

/// Cambios del docente en un grupo. Null: vale lo que propone Kipu.
class AjusteRefuerzo {
  final String? meta;
  final String? actividades;
  final String cuando;

  /// Estudiantes que quitó del grupo.
  final Set<int> fuera;

  /// Si el grupo sale en el plan.
  final bool incluido;
  const AjusteRefuerzo({
    this.meta,
    this.actividades,
    this.cuando = '',
    this.fuera = const {},
    this.incluido = true,
  });

  AjusteRefuerzo copiar({
    String? meta,
    String? actividades,
    String? cuando,
    Set<int>? fuera,
    bool? incluido,
  }) => AjusteRefuerzo(
    meta: meta ?? this.meta,
    actividades: actividades ?? this.actividades,
    cuando: cuando ?? this.cuando,
    fuera: fuera ?? this.fuera,
    incluido: incluido ?? this.incluido,
  );

  Map<String, Object?> aJson() => {
    if (meta != null) 'm': meta,
    if (actividades != null) 'a': actividades,
    if (cuando.isNotEmpty) 'c': cuando,
    if (fuera.isNotEmpty) 'f': fuera.toList(),
    if (!incluido) 'x': true,
  };

  static AjusteRefuerzo deJson(Map j) => AjusteRefuerzo(
    meta: j['m'] as String?,
    actividades: j['a'] as String?,
    cuando: j['c'] as String? ?? '',
    fuera: {for (final x in (j['f'] as List?) ?? const []) x as int},
    incluido: j['x'] != true,
  );
}

extension RefuerzoDb on KipuDb {
  Future<Map<String, Object?>> _leerRefuerzo(int cursoId) async {
    try {
      final t = await leerAjuste('refuerzo_curso_$cursoId');
      return (jsonDecode(t ?? '{}') as Map).cast<String, Object?>();
    } catch (_) {
      return {};
    }
  }

  /// Ajustes de cada grupo en un periodo: {idGrupo: ajuste}.
  Future<Map<String, AjusteRefuerzo>> leerRefuerzo(
    int cursoId,
    int periodo,
  ) async => {
    for (final e in (await _leerRefuerzo(cursoId)).entries)
      if (e.key.startsWith('$periodo|'))
        e.key.substring('$periodo|'.length): AjusteRefuerzo.deJson(
          e.value as Map,
        ),
  };

  Future<void> guardarRefuerzo(
    int cursoId,
    int periodo,
    Map<String, AjusteRefuerzo> l,
  ) => transaction(() async {
    final m = await _leerRefuerzo(cursoId);
    for (final MapEntry(:key, :value) in l.entries) {
      final j = value.aJson();
      if (j.isEmpty) {
        m.remove('$periodo|$key');
      } else {
        m['$periodo|$key'] = j;
      }
    }
    await guardarAjuste('refuerzo_curso_$cursoId', jsonEncode(m));
  });
}

// ───────────────────────── Actividades sugeridas ─────────────────────────

/// Tres actividades para reforzar una competencia.
List<String> actividadesRefuerzo(String competencia, String nivelEducativo) =>
    (nivelEducativo == 'Inicial' ? _inicial[competencia] : null) ??
    _actividades[competencia] ??
    const [
      'Repasar la idea principal con un ejemplo sencillo.',
      'Practicar en pareja con ayuda del docente.',
      'Mostrar lo aprendido con una tarea corta.',
    ];

const _actividades = <String, List<String>>{
  'identidad': [
    'Completar una ficha «Me siento… porque…» con situaciones del aula.',
    'Conversar en pareja sobre una decisión difícil y sus consecuencias.',
    'Escribir un compromiso personal y revisarlo a la semana.',
  ],
  'motricidad': [
    'Realizar un circuito corto de equilibrio, saltos y cambios de dirección.',
    'Practicar por partes el movimiento que cuesta, primero lento.',
    'Crear en grupo una secuencia de cuatro movimientos y mostrarla.',
  ],
  'saludable': [
    'Registrar durante tres días lo que come, bebe y duerme.',
    'Tomarse el pulso antes y después del ejercicio y comentar el cambio.',
    'Elegir un hábito por mejorar y anotar cada día si lo cumplió.',
  ],
  'sociomotriz': [
    'Jugar en equipos pequeños con una sola regla nueva por vez.',
    'Acordar antes del juego quién hace qué y revisarlo al terminar.',
    'Practicar pases y ubicación en parejas y luego en grupos de cuatro.',
  ],
  'aprecia': [
    'Observar una obra con tres preguntas: qué veo, qué siento, qué significa.',
    'Buscar de dónde viene la obra y contarlo con sus palabras.',
    'Comparar dos obras y explicar cuál prefiere y por qué.',
  ],
  'crea': [
    'Hacer dos bocetos antes de empezar y elegir uno.',
    'Probar un material o una técnica en un trabajo pequeño.',
    'Presentar la obra y explicar una decisión que tomó.',
  ],
  'oral': [
    'Preparar una exposición de un minuto con tres ideas en tarjetas.',
    'Practicar en pareja: uno habla y el otro repite lo que entendió.',
    'Grabarse, escucharse y mejorar un aspecto de su exposición.',
  ],
  'lee': [
    'Leer un texto corto y subrayar la idea principal de cada párrafo.',
    'Responder preguntas literales y después dos de deducir, señalando la pista.',
    'Contar el texto con sus palabras y dar una opinión con una razón.',
  ],
  'escribe': [
    'Ordenar sus ideas en un esquema de inicio, desarrollo y cierre.',
    'Escribir un párrafo usando tres conectores.',
    'Revisar en pareja con una lista de cotejo y escribir la versión final.',
  ],
  'oral-l2': [
    'Practicar diálogos cortos de situaciones cotidianas en castellano.',
    'Describir una imagen con oraciones completas.',
    'Aprender cinco palabras nuevas y usarlas en una conversación.',
  ],
  'lee-l2': [
    'Leer en voz alta un texto corto con apoyo de imágenes.',
    'Relacionar palabras nuevas con dibujos o ejemplos.',
    'Contar de qué trata el texto con dos o tres oraciones.',
  ],
  'escribe-l2': [
    'Completar oraciones con palabras de un banco.',
    'Escribir tres oraciones sobre una imagen y unirlas en un párrafo.',
    'Corregir el texto con ayuda y copiar la versión final.',
  ],
  'oral-ing': [
    'Repetir y representar un diálogo corto en inglés.',
    'Responder preguntas personales con oraciones completas.',
    'Practicar la pronunciación de diez palabras de la unidad.',
  ],
  'lee-ing': [
    'Leer un texto corto en inglés y marcar las palabras conocidas.',
    'Unir palabras nuevas con su imagen o significado.',
    'Responder tres preguntas señalando dónde está la respuesta.',
  ],
  'escribe-ing': [
    'Ordenar palabras para formar oraciones en inglés.',
    'Escribir cinco oraciones siguiendo un modelo.',
    'Revisar mayúsculas, verbos y orden con una lista corta.',
  ],
  'convive': [
    'Analizar un conflicto del aula y proponer dos soluciones.',
    'Practicar cómo pedir algo y cómo decir que no con respeto.',
    'Cumplir una responsabilidad del aula durante una semana.',
  ],
  'historia': [
    'Ordenar en una línea de tiempo los hechos principales.',
    'Completar un cuadro de causas, hecho y consecuencias.',
    'Comparar dos fuentes cortas y decir en qué se parecen.',
  ],
  'ambiente': [
    'Ubicar en un mapa los lugares del tema y explicar su leyenda.',
    'Completar un cuadro con problema, causa y posible solución.',
    'Observar un problema del entorno y proponer una acción.',
  ],
  'economia': [
    'Clasificar gastos de la casa en necesidades y deseos.',
    'Preparar un presupuesto sencillo para una semana.',
    'Comparar precios de tres productos y elegir con una razón.',
  ],
  'indaga': [
    'Escribir una pregunta que se pueda investigar y su posible respuesta.',
    'Repetir una experiencia corta y anotar los datos en una tabla.',
    'Escribir una conclusión que use los datos de la tabla.',
  ],
  'explica': [
    'Hacer un esquema con las ideas principales y sus relaciones.',
    'Explicar el tema a un compañero con un ejemplo de la vida diaria.',
    'Resolver tres preguntas de «por qué» usando lo aprendido.',
  ],
  'disena': [
    'Describir el problema y dibujar la solución con sus partes.',
    'Construir un modelo sencillo con material reciclado.',
    'Probarlo, anotar qué falló y mejorar una parte.',
  ],
  'cantidad': [
    'Representar el problema con dibujos o material antes de operar.',
    'Resolver tres problemas parecidos, de menor a mayor dificultad.',
    'Comprobar el resultado y explicar el procedimiento a un compañero.',
  ],
  'regularidad': [
    'Completar secuencias y decir la regla con sus palabras.',
    'Usar una balanza dibujada para resolver igualdades.',
    'Pasar una situación a una tabla y luego a una expresión.',
  ],
  'forma': [
    'Construir o dibujar la figura y marcar sus medidas.',
    'Medir objetos del aula y calcular perímetros o áreas.',
    'Resolver dos problemas haciendo primero un dibujo.',
  ],
  'datos': [
    'Hacer una encuesta corta y ordenar los datos en una tabla.',
    'Pasar la tabla a un gráfico y ponerle título.',
    'Escribir dos conclusiones que se vean en el gráfico.',
  ],
  'emprende': [
    'Entrevistar a dos personas para conocer una necesidad.',
    'Repartir tareas en el equipo y anotar fechas.',
    'Practicar la técnica que cuesta con una guía paso a paso.',
  ],
  'fe-identidad': [
    'Leer un relato corto y conversar qué enseña.',
    'Relacionar esa enseñanza con una situación de su vida.',
    'Proponer una acción concreta para la semana.',
  ],
  'fe-encuentro': [
    'Compartir un ejemplo de solidaridad que haya visto.',
    'Preparar en grupo una acción sencilla de ayuda.',
    'Escribir cómo se sintió al realizarla.',
  ],
  'tic': [
    'Buscar un dato en dos páginas y comparar si coinciden.',
    'Organizar sus archivos en carpetas con nombres claros.',
    'Crear una presentación corta y anotar de dónde sacó la información.',
  ],
  'autonomo': [
    'Escribir una meta pequeña para la semana.',
    'Armar un horario de estudio y marcar lo cumplido.',
    'Conversar qué le ayudó y qué cambiará la próxima semana.',
  ],
};

const _inicial = <String, List<String>>{
  'identidad': [
    'Jugar a reconocer emociones con caritas y espejo.',
    'Practicar una rutina de cuidado con ayuda de imágenes.',
    'Contar en la asamblea algo que le gusta y algo que no.',
  ],
  'convive': [
    'Jugar por turnos con un objeto que indique a quién le toca.',
    'Representar con títeres cómo pedir y compartir.',
    'Cumplir un encargo sencillo del aula.',
  ],
  'fe-identidad': [
    'Dibujar algo por lo que está agradecido.',
    'Escuchar un relato corto y conversar sobre el buen trato.',
    'Hacer un gesto de cariño a un compañero.',
  ],
  'motricidad': [
    'Pasar un circuito de saltar, gatear y caminar sobre una línea.',
    'Ensartar, rasgar y modelar con plastilina.',
    'Bailar siguiendo ritmos rápidos y lentos.',
  ],
  'oral': [
    'Contar qué hizo el fin de semana con ayuda de una foto.',
    'Jugar a describir un objeto sin decir su nombre.',
    'Cantar y repetir rimas cortas.',
  ],
  'lee': [
    'Mirar la portada y decir de qué tratará el cuento.',
    'Ordenar tres imágenes de un cuento conocido.',
    'Decir qué personaje le gustó y por qué.',
  ],
  'escribe': [
    'Reconocer y armar su nombre con letras móviles.',
    'Dibujar un mensaje y contar qué dice.',
    'Hacer una lista a su manera para un juego.',
  ],
  'crea': [
    'Explorar un material nuevo, como témpera o arcilla.',
    'Inventar sonidos con objetos del aula.',
    'Contar qué quiso representar en su obra.',
  ],
  'oral-l2': [
    'Jugar con canciones y saludos en castellano.',
    'Nombrar objetos del aula con apoyo de imágenes.',
    'Pedir algo con una frase corta.',
  ],
  'cantidad': [
    'Agrupar tapitas por color o tamaño y decir por qué.',
    'Contar objetos tocándolos uno por uno.',
    'Jugar a la tiendita con cantidades pequeñas.',
  ],
  'forma': [
    'Buscar en el aula objetos con la misma forma.',
    'Construir con bloques siguiendo un modelo.',
    'Jugar a poner objetos arriba, abajo, cerca y lejos.',
  ],
  'indaga': [
    'Observar una planta o insecto con lupa y dibujarlo.',
    'Probar qué objetos flotan y decir antes qué cree que pasará.',
    'Contar con sus palabras lo que descubrió.',
  ],
  'tic': [
    'Explorar un aparato por turnos y con acompañamiento.',
    'Tomar una foto y contar qué muestra.',
    'Conversar sobre cómo cuidar los aparatos.',
  ],
  'autonomo': [
    'Elegir qué jugar y buscar sus materiales.',
    'Terminar una actividad corta antes de pasar a otra.',
    'Contar qué fue fácil y qué fue difícil.',
  ],
};
