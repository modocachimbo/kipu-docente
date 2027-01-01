/// Por qué se cortó el dictado.
enum FallaVoz { permiso, red, idioma, noDisponible, otra }

/// Idioma en que se dicta.
const idiomaDictado = 'es-PE';

/// Convierte la voz en texto, por ratos: cada [escuchar] dura hasta que la
/// persona hace una pausa larga. `Dictado` los encadena.
abstract class MotorVoz {
  /// Empieza a escuchar. [alOir] recibe siempre todo el texto de este rato
  /// (va cambiando mientras se habla) y [alTerminar] se llama una sola vez.
  /// Un rato sin voz termina sin falla.
  Future<void> escuchar({
    required void Function(String texto) alOir,
    required void Function(FallaVoz? falla) alTerminar,
  });

  /// Deja de escuchar; todavía puede llegar el último texto.
  void parar();

  /// Corta al momento: ya no llama a nadie.
  void cancelar();
}
