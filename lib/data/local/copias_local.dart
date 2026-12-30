/// Copias guardadas en este equipo. En el celular van a una carpeta de la
/// app; en la web no hay carpeta (se descarga el archivo).
library;

export 'copias_local_web.dart' if (dart.library.io) 'copias_local_io.dart';
