/// Frases de ánimo del saludo de Inicio. Cambian según el día de la semana y
/// la hora, y cada día toca una distinta de la lista (no cambian al recargar).
library;

const _lunes = [
  '¡Arrancamos la semana con todo, profe!',
  'Lunes de café y buenas ideas. ¡Tú puedes!',
  'Semana nueva, oportunidades nuevas para tus estudiantes.',
  'Un buen lunes marca el ritmo de toda la semana.',
];

const _martes = [
  'Martes con energía: ya entraste en ritmo.',
  'Cada clase de hoy suma. ¡Sigue así!',
  'Tus estudiantes aprenden más de lo que crees.',
  'Paso a paso se llega lejos, profe.',
];

const _miercoles = [
  '¡Mitad de semana! Ya pasaste lo más difícil.',
  'Miércoles: la semana ya va de bajada.',
  'Respira, sonríe y a seguir enseñando.',
  'Ya vas a la mitad. ¡Qué bien lo estás haciendo!',
];

const _jueves = [
  '¡Aguanta, profe! Ya solo falta un día.',
  'Jueves: el viernes ya se ve desde aquí.',
  'Un día más y llega el merecido descanso.',
  'Último esfuerzo antes del viernes. ¡Vamos!',
];

const _viernes = [
  '¡Último empujón de la semana!',
  '¡Por fin viernes! Cierra la semana con broche de oro.',
  'Viernes de sonrisas: lo lograste otra vez.',
  'Hoy se termina la semana. ¡Gracias por tanto, profe!',
];

const _viernesNoche = [
  '¡Llegó el fin de semana! Te lo ganaste.',
  'Semana cumplida. Hoy toca descansar.',
  'Apaga el modo profe y disfruta tu viernes.',
];

const _sabado = [
  '¡Disfruta tu descanso, te lo ganaste!',
  'Sábado para ti: recarga energías.',
  'Hoy no hay timbre. ¡A disfrutar!',
  'Un buen descanso también es parte de enseñar bien.',
];

const _domingo = [
  'Domingo tranquilo: mañana arrancamos otra vez.',
  'Descansa hoy, que el lunes te espera con todo.',
  'Prepara un café y planifica con calma tu semana.',
  'Disfruta tu domingo, profe. Te lo mereces.',
];

const _noche = [
  'Ya cumpliste por hoy. ¡A descansar!',
  'Buen trabajo hoy, profe. Mañana seguimos.',
  'Cierra la libreta: el descanso también cuenta.',
];

const _madrugada = [
  'Ya es tarde, profe. Descansa, mañana será un gran día.',
  'Hora de dormir, profe. Tus estudiantes te necesitan con energía.',
];

/// Frase del momento. [ahora] decide el día y la hora; la frase de la lista
/// se elige por el número de día del año, así cambia a diario.
String fraseDelDia(DateTime ahora) {
  final h = ahora.hour;
  final lista = switch (ahora.weekday) {
    _ when h < 5 => _madrugada,
    DateTime.friday when h >= 17 => _viernesNoche,
    DateTime.saturday => _sabado,
    DateTime.sunday => _domingo,
    _ when h >= 20 => _noche,
    DateTime.monday => _lunes,
    DateTime.tuesday => _martes,
    DateTime.wednesday => _miercoles,
    DateTime.thursday => _jueves,
    _ => _viernes,
  };
  final diaDelAnio = ahora.difference(DateTime(ahora.year)).inDays;
  return lista[diaDelAnio % lista.length];
}

/// «Buenos días», «Buenas tardes» o «Buenas noches».
String saludoDeHora(DateTime ahora) => switch (ahora.hour) {
  >= 5 && < 12 => 'Buenos días',
  >= 12 && < 19 => 'Buenas tardes',
  _ => 'Buenas noches',
};
