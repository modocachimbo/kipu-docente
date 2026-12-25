import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:image_picker/image_picker.dart';

import '../data/database.dart';
import '../data/instrumentos.dart' show sinTildes;
import '../data/registro.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/ventana.dart';

/// Foto del estudiante o, si no tiene, las iniciales de su primer apellido y
/// su primer nombre.
class AvatarEstudiante extends StatelessWidget {
  final Estudiante estudiante;
  final double tam;
  const AvatarEstudiante(this.estudiante, {super.key, this.tam = 36});

  static const _tonos = [
    (Color(0xFFE6E8FB), Color(0xFF3A44B0)),
    (Color(0xFFE2ECFD), Color(0xFF2557C7)),
    (Color(0xFFD9F4EC), Color(0xFF0E7A5F)),
    (Color(0xFFFCE3EE), Color(0xFFB8336C)),
    (Color(0xFFFDE9DB), Color(0xFFC25A16)),
    (Color(0xFFE9E6FD), Color(0xFF5B4BD6)),
  ];

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(tam * .34);
    final foto = estudiante.foto;
    if (foto != null) {
      return ClipRRect(
        borderRadius: radio,
        child: Image.memory(foto, width: tam, height: tam, fit: BoxFit.cover),
      );
    }
    final (fondo, texto) = _tonos[estudiante.id % _tonos.length];
    return Container(
      width: tam,
      height: tam,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fondo, borderRadius: radio),
      child: Text(
        iniciales(estudiante),
        style: TextStyle(
          color: texto,
          fontSize: tam * .36,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Pide una foto de la galería, ya reducida para no llenar la base de datos.
Future<Uint8List?> elegirFoto() async {
  final img = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 320,
    maxHeight: 320,
    imageQuality: 82,
  );
  return img?.readAsBytes();
}

/// Ventana para pegar la lista completa de estudiantes del curso.
Future<void> pegarLista(BuildContext context, int cursoId, {int periodo = 1}) =>
    _revisarYAgregar(context, cursoId, periodo, null);

/// Muestra a quiénes se va a agregar y, si el docente acepta, los guarda.
/// Sin [filas], la ventana pide pegar la lista.
Future<void> _revisarYAgregar(
  BuildContext context,
  int cursoId,
  int periodo,
  List<FilaExcel>? filas,
) async {
  final actuales = await db.verEstudiantes(cursoId).first;
  if (!context.mounted) return;
  final elegidas = await ventanaCentrada<List<FilaExcel>>(
    context: context,
    ancho: 520,
    builder: (_) => _RevisarLista(filas: filas, actuales: actuales),
  );
  if (elegidas == null) return;
  final r = await agregarEstudiantes(cursoId, periodo, elegidas);
  if (context.mounted) _avisarAgregados(context, r);
}

class _RevisarLista extends StatefulWidget {
  final List<FilaExcel>? filas;
  final List<Estudiante> actuales;
  const _RevisarLista({required this.filas, required this.actuales});

  @override
  State<_RevisarLista> createState() => _RevisarListaState();
}

class _RevisarListaState extends State<_RevisarLista> {
  final _texto = TextEditingController();
  late List<FilaExcel> _filas = widget.filas ?? const [];
  late final _yaEsta = buscadorRepetidos(widget.actuales);
  bool get _pegar => widget.filas == null;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _delPortapapeles() async {
    final t = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted || t.trim().isEmpty) return;
    _texto.text = t;
    setState(() => _filas = leerLista(t));
  }

  @override
  Widget build(BuildContext context) {
    final nuevos = [
      for (final f in _filas)
        if (!_yaEsta(f)) f,
    ];
    final repetidos = _filas.length - nuevos.length;
    final sinNombres = nuevos.where((f) => f.nombres.isEmpty).length;
    const ambar = Color(0xFFB86E00);
    Widget nota(String t, Color c) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(t, style: TextStyle(fontSize: 13, color: c)),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Cabeza(
            _pegar ? KipuIcono.pegar : KipuIcono.columna,
            _pegar ? ColorAccion.copiar : ColorAccion.excel,
            _pegar ? 'Pegar lista' : 'Revisa la lista',
            _pegar
                ? 'Un estudiante por línea, desde Excel o SIAGIE'
                : 'Estos estudiantes están en tu Excel',
          ),
          if (_pegar) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _texto,
              autofocus: true,
              maxLines: 7,
              minLines: 5,
              onChanged: (t) => setState(() => _filas = leerLista(t)),
              decoration: const InputDecoration(
                hintText:
                    'QUISPE MAMANI, Luz Angélica\n'
                    'RIVERA DÍAZ, Luna',
              ),
            ),
            if (_texto.text.isEmpty) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Material(
                  color: Color.lerp(ColorAccion.copiar, Colors.white, .88),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _delPortapapeles,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          KipuIcon(
                            KipuIcono.pegar,
                            size: 17,
                            color: ColorAccion.copiar,
                          ),
                          SizedBox(width: 7),
                          Text(
                            'Pegar lo que copié',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: ColorAccion.copiar,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
          if (_filas.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              nuevos.length == 1
                  ? '1 estudiante nuevo'
                  : '${nuevos.length} estudiantes nuevos',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            if (repetidos > 0)
              nota(
                repetidos == 1
                    ? '1 ya está en el curso y no se repite.'
                    : '$repetidos ya están en el curso y no se repiten.',
                KipuColores.gris,
              ),
            if (sinNombres > 0)
              nota(
                '${sinNombres == 1 ? '1 línea' : '$sinNombres líneas'} sin '
                'nombres: separa los apellidos y los nombres con una coma.',
                ambar,
              ),
            const SizedBox(height: 10),
            Container(
              constraints: const BoxConstraints(maxHeight: 220),
              decoration: BoxDecoration(
                color: KipuColores.fondo,
                borderRadius: BorderRadius.circular(14),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: _filas.length,
                itemBuilder: (_, i) {
                  final f = _filas[i];
                  final ya = _yaEsta(f);
                  final color = ya ? KipuColores.gris : KipuColores.tinta;
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 28,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: KipuColores.gris,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            [
                              f.apellidos.toUpperCase(),
                              if (f.nombres.isNotEmpty) f.nombres,
                            ].join(', '),
                            style: TextStyle(fontSize: 14, color: color),
                          ),
                        ),
                        if (ya || f.nombres.isEmpty)
                          Text(
                            ya ? 'Ya está' : 'Sin nombres',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: ya ? KipuColores.gris : ambar,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ] else if (!_pegar)
            nota('No encontré estudiantes en el archivo.', ambar),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: nuevos.isEmpty
                      ? null
                      : () => Navigator.pop(context, _filas),
                  child: Text(
                    nuevos.isEmpty ? 'Agregar' : 'Agregar ${nuevos.length}',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Cabecera de las ventanas de importar: ícono, título y cerrar.
class _Cabeza extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String titulo;
  final String subtitulo;
  const _Cabeza(this.icono, this.color, this.titulo, this.subtitulo);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Cuadrito(icono, color, tam: 42),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            Text(
              subtitulo,
              style: const TextStyle(fontSize: 13, color: KipuColores.gris),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Cerrar',
        onPressed: () => Navigator.pop(context),
        icon: const KipuIcon(
          KipuIcono.cerrar,
          size: 20,
          color: KipuColores.gris,
        ),
      ),
    ],
  );
}

/// Dice si alguien ya está en el curso (mismo nombre o mismo DNI).
bool Function(FilaExcel) buscadorRepetidos(List<Estudiante> actuales) {
  String nombre(String ap, String no) =>
      sinTildes('$ap|$no').replaceAll(RegExp(r'\s+'), ' ').trim();
  // Nombre -> DNI de los que ya estaban. Dos personas pueden llamarse igual:
  // si las dos tienen DNI y es distinto, no es la misma.
  final antes = <String, String?>{};
  final dnis = <String>{};
  for (final e in actuales) {
    antes[nombre(e.apellidos, e.nombres)] = e.dni;
    if (e.dni != null) dnis.add(e.dni!);
  }
  return (x) {
    if (x.dni != null && dnis.contains(x.dni)) return true;
    final n = nombre(x.apellidos, x.nombres);
    return antes.containsKey(n) && (x.dni == null || antes[n] == null);
  };
}

/// Agrega los que todavía no están en el curso (mismo nombre o mismo DNI), así
/// importar dos veces la misma lista no los repite.
Future<({int nuevos, int repetidos})> agregarEstudiantes(
  int cursoId,
  int periodo,
  List<FilaExcel> filas,
) => db.transaction(() async {
  final yaEsta = buscadorRepetidos(await db.verEstudiantes(cursoId).first);
  var nuevos = 0;
  for (final x in filas) {
    if (yaEsta(x)) continue;
    await db.guardarEstudiante(
      EstudiantesCompanion.insert(
        cursoId: cursoId,
        apellidos: x.apellidos.toUpperCase(),
        nombres: x.nombres,
        dni: Value(x.dni),
        apoderado: Value(x.apoderado),
        telefono: Value(x.telefono),
        desde: Value(periodo),
      ),
    );
    nuevos++;
  }
  return (nuevos: nuevos, repetidos: filas.length - nuevos);
});

void _avisarAgregados(BuildContext context, ({int nuevos, int repetidos}) r) {
  final texto = r.nuevos == 0 && r.repetidos == 0
      ? 'No encontré estudiantes en la lista.'
      : [
          r.nuevos == 1
              ? 'Se agregó 1 estudiante.'
              : 'Se agregaron ${r.nuevos} estudiantes.',
          if (r.repetidos > 0)
            r.repetidos == 1
                ? '1 ya estaba en el curso.'
                : '${r.repetidos} ya estaban en el curso.',
        ].join(' ');
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
}

/// Convierte "APELLIDOS, Nombres" (o separado por tabulación) en sus partes.
(String, String)? separarNombre(String linea) {
  final limpio = linea.trim();
  if (limpio.isEmpty) return null;
  for (final sep in [',', '\t']) {
    final i = limpio.indexOf(sep);
    if (i > 0) {
      return (limpio.substring(0, i).trim(), limpio.substring(i + 1).trim());
    }
  }
  return (limpio, '');
}

/// Lee una lista pegada. Acepta «APELLIDOS, Nombres», las columnas de Excel
/// (apellidos en una o dos columnas, nombres y DNI) y la numeración al inicio.
List<FilaExcel> leerLista(String texto) {
  final r = <FilaExcel>[];
  for (final cruda in texto.split('\n')) {
    final linea = cruda.trim().replaceFirst(
      RegExp(r'^\d+(\s*[.)-]\s*|\s+)'),
      '',
    );
    if (linea.isEmpty || linea.toUpperCase().startsWith('APELLIDO')) continue;
    String? dni;
    final partes = <String>[];
    for (final p in linea.split('\t').map((p) => p.trim())) {
      if (p.isEmpty) continue;
      if (RegExp(r'^\d{8,12}$').hasMatch(p)) {
        dni ??= p;
      } else {
        partes.add(p);
      }
    }
    if (partes.isEmpty) continue;
    final (String, String)? e = partes.first.contains(',') || partes.length < 3
        ? separarNombre(partes.join('\t'))
        // Apellido paterno, materno y nombres en columnas separadas.
        : ('${partes[0]} ${partes[1]}', partes[2]);
    if (e == null) continue;
    r.add((
      apellidos: e.$1,
      nombres: e.$2,
      dni: dni,
      apoderado: null,
      telefono: null,
    ));
  }
  return r;
}

/// Opciones para traer la lista completa del curso.
Future<void> importarEstudiantes(
  BuildContext context,
  int cursoId, {
  required int periodo,
}) async {
  final v = await ventanaCentrada<String>(
    context: context,
    builder: (ctx) {
      Widget opcion(String id, KipuIcono i, Color c, String t, String d) =>
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 2,
            ),
            leading: Cuadrito(i, c),
            title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(d),
            trailing: const KipuIcon(
              KipuIcono.derecha,
              size: 18,
              color: KipuColores.gris,
            ),
            onTap: () => Navigator.pop(ctx, id),
          );
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: _Cabeza(
                KipuIcono.estudiantes,
                ColorAccion.agregar,
                'Importar estudiantes',
                'Trae la lista completa del curso',
              ),
            ),
            opcion(
              'pegar',
              KipuIcono.pegar,
              ColorAccion.copiar,
              'Pegar lista',
              'Copia apellidos y nombres del Excel o SIAGIE',
            ),
            opcion(
              'subir',
              KipuIcono.columna,
              ColorAccion.excel,
              'Subir Excel',
              'Con la plantilla llena: apellidos, nombres, DNI…',
            ),
            opcion(
              'plantilla',
              KipuIcono.descargar,
              ColorAccion.mover,
              'Descargar plantilla de Excel',
              'Llénala y luego súbela',
            ),
            const SizedBox(height: 12),
          ],
        ),
      );
    },
  );
  if (!context.mounted) return;
  switch (v) {
    case 'pegar':
      await pegarLista(context, cursoId, periodo: periodo);
    case 'plantilla':
      await FilePicker.saveFile(
        fileName: 'plantilla-estudiantes.xlsx',
        bytes: plantillaExcel(),
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    case 'subir':
      final f = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );
      if (f == null) return;
      final List<FilaExcel> filas;
      try {
        filas = leerExcel(await f.xFile.readAsBytes());
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No se pudo leer el archivo. Usa la plantilla de Excel.',
              ),
            ),
          );
        }
        return;
      }
      if (context.mounted) {
        await _revisarYAgregar(context, cursoId, periodo, filas);
      }
  }
}

const _columnasExcel = ['APELLIDOS', 'NOMBRES', 'DNI', 'APODERADO', 'CELULAR'];

/// Fila de muestra de la plantilla; si se queda al subirla, no se importa.
const _ejemplo = ('QUISPE MAMANI', 'Luz Angélica', '74512345');

Uint8List plantillaExcel() {
  final x = Excel.createExcel();
  final hoja = x[x.getDefaultSheet()!];
  hoja.appendRow([for (final c in _columnasExcel) TextCellValue(c)]);
  hoja.appendRow([
    TextCellValue(_ejemplo.$1),
    TextCellValue(_ejemplo.$2),
    TextCellValue(_ejemplo.$3),
    TextCellValue('Rosa Mamani'),
    TextCellValue('987654321'),
  ]);
  for (var i = 0; i < _columnasExcel.length; i++) {
    hoja.setColumnWidth(i, i < 2 ? 28 : 16);
  }
  return Uint8List.fromList(x.encode()!);
}

typedef FilaExcel = ({
  String apellidos,
  String nombres,
  String? dni,
  String? apoderado,
  String? telefono,
});

/// Lee la plantilla: salta los títulos, el ejemplo que trae y las filas sin
/// apellidos.
List<FilaExcel> leerExcel(List<int> bytes) {
  final x = Excel.decodeBytes(bytes);
  final hoja = x.tables.values.firstOrNull;
  if (hoja == null) return [];
  String? celda(List<Data?> fila, int i) {
    if (i >= fila.length) return null;
    final t = fila[i]?.value?.toString().trim() ?? '';
    return t.isEmpty ? null : t;
  }

  final r = <FilaExcel>[];
  for (final fila in hoja.rows) {
    final ap = celda(fila, 0);
    if (ap == null || ap.toUpperCase().startsWith('APELLIDO')) continue;
    var nombres = celda(fila, 1);
    var apellidos = ap;
    // Si vino todo en una columna, "APELLIDOS, Nombres".
    if (nombres == null) {
      final partes = separarNombre(ap);
      if (partes == null) continue;
      (apellidos, nombres) = partes;
    }
    if (apellidos == _ejemplo.$1 &&
        nombres == _ejemplo.$2 &&
        celda(fila, 2) == _ejemplo.$3) {
      continue;
    }
    r.add((
      apellidos: apellidos,
      nombres: nombres,
      dni: celda(fila, 2),
      apoderado: celda(fila, 3),
      telefono: celda(fila, 4),
    ));
  }
  return r;
}
