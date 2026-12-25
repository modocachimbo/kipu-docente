import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

enum TipoArchivo {
  pdf('pdf', 'PDF', 'application/pdf'),
  excel(
    'xlsx',
    'Excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );

  final String extension;
  final String nombre;
  final String mime;
  const TipoArchivo(this.extension, this.nombre, this.mime);
}

/// Ya se está preparando un archivo: otro toque no descarga dos veces.
var _ocupado = false;

/// Crea un archivo y lo guarda, igual en toda la app: avisa que se está
/// preparando, que terminó o que falló. [nombre] va sin extensión y [que] es
/// lo que se descarga («Asistencia»). Devuelve true si se guardó.
Future<bool> descargarArchivo(
  BuildContext context, {
  required String nombre,
  required TipoArchivo tipo,
  required String que,
  required Future<Uint8List> Function() crear,
}) async {
  if (_ocupado) return false;
  _ocupado = true;
  final avisos = ScaffoldMessenger.of(context);
  // Quita también los que esperan turno: si no, «Preparando…» se queda.
  void avisar(String t) => avisos
    ..clearSnackBars()
    ..removeCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));
  avisar('Preparando el ${tipo.nombre}…');
  try {
    // Un respiro para que el aviso se vea: crear el archivo ocupa la app.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final ruta = await FilePicker.saveFile(
      fileName: '$nombre.${tipo.extension}',
      bytes: await crear(),
      mimeType: tipo.mime,
    );
    // En la web nunca hay ruta; en el celular, sin ruta es que se canceló.
    if (!kIsWeb && ruta == null) {
      avisos.clearSnackBars();
      return false;
    }
    avisar('$que: ${tipo.nombre} descargado');
    return true;
  } catch (_) {
    avisar('No se pudo descargar el ${tipo.nombre}. Inténtalo otra vez.');
    return false;
  } finally {
    _ocupado = false;
  }
}
