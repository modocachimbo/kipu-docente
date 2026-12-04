import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/copias.dart';
import 'package:kipu/data/respaldo.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

void main() {
  test('ajustes que no viajan en la copia', () {
    expect(ajusteLocal('sesion'), isTrue);
    expect(ajusteLocal('cuenta'), isTrue);
    expect(ajusteLocal('plan'), isTrue);
    expect(ajusteLocal('respaldo_estado'), isTrue);
    expect(ajusteLocal('nombre'), isFalse);
    expect(ajusteLocal('colores_notas'), isFalse);
  });

  test('ajustes de copias se guardan', () {
    const a = AjustesCopias(
      frecuencia: Frecuencia.semanal,
      conservar: 20,
      todasEnDrive: true,
    );
    final b = AjustesCopias.deTexto(a.aTexto());
    expect(b.frecuencia, Frecuencia.semanal);
    expect(b.conservar, 20);
    expect(b.todasEnDrive, isTrue);
    expect(AjustesCopias.deTexto('x').frecuencia, Frecuencia.cambios);
    expect(
      const AjustesCopias(frecuencia: Frecuencia.diaria).intervalo,
      const Duration(days: 1),
    );
  });

  test('copia y restauración de ida y vuelta', () async {
    final a = KipuDb(NativeDatabase.memory());
    addTearDown(a.close);
    await cargarDatosDeEjemplo(a);
    await a.guardarAjuste('sesion', 'equipo-a');
    final c = await a.crearCopia(dispositivo: 'Prueba');
    expect(c.info.estudiantes, greaterThan(0));
    expect(c.nombreArchivo, endsWith('.kipu'));

    final b = KipuDb(NativeDatabase.memory());
    addTearDown(b.close);
    await b.guardarAjuste('sesion', 'equipo-b');
    await b.guardarAjuste('nombre', 'Otro');
    final info = await b.restaurarCopia(c.bytes);
    expect(info.dispositivo, 'Prueba');

    Future<int> cuenta(KipuDb db, String t) async =>
        (await db.customSelect('SELECT COUNT(*) AS n FROM "$t"').getSingle())
            .read<int>('n');
    for (final t in a.allTables) {
      if (t.actualTableName == 'ajustes') continue;
      expect(
        await cuenta(b, t.actualTableName),
        await cuenta(a, t.actualTableName),
        reason: t.actualTableName,
      );
    }
    // La sesión es de cada equipo; el perfil viaja en la copia.
    expect(await b.leerAjuste('sesion'), 'equipo-b');
    expect(await b.leerAjuste('nombre'), await a.leerAjuste('nombre'));
    // La misma información da la misma huella.
    expect((await b.crearCopia(dispositivo: 'Prueba')).huella, c.huella);
  });

  test('copia anónima y archivos que no son copias', () async {
    final a = KipuDb(NativeDatabase.memory());
    addTearDown(a.close);
    await cargarDatosDeEjemplo(a);
    final c = await a.crearCopia(dispositivo: 'Prueba', anonima: true);
    final b = KipuDb(NativeDatabase.memory());
    addTearDown(b.close);
    await b.restaurarCopia(c.bytes);
    final e = await b
        .customSelect('SELECT nombres, dni, foto FROM estudiantes')
        .get();
    expect(e.every((f) => f.read<String>('nombres') == 'Estudiante'), isTrue);
    expect(
      e.every((f) => f.data['dni'] == null && f.data['foto'] == null),
      isTrue,
    );
    expect(
      () => b.leerInfo(Uint8List.fromList([1, 2, 3])),
      throwsA(isA<CopiaInvalida>()),
    );
  });

  test('la copia anónima no lleva nombres ni comentarios reales', () async {
    final a = KipuDb(NativeDatabase.memory());
    addTearDown(a.close);
    await cargarDatosDeEjemplo(a);
    final alumnos = await a.select(a.estudiantes).get();
    final c = await a.crearCopia(dispositivo: 'Prueba', anonima: true);
    final texto = utf8.decode(GZipDecoder().decodeBytes(c.bytes));
    for (final e in alumnos) {
      expect(texto.contains(e.apellidos), isFalse, reason: e.apellidos);
    }
    final m = jsonDecode(texto) as Map<String, dynamic>;
    final tablas = m['tablas'] as Map<String, dynamic>;
    for (final cu in tablas['cursos'] as List) {
      expect((cu as Map)['tutor_celular'], isNull);
    }
    for (final aj in tablas['ajustes'] as List) {
      final k = (aj as Map)['clave'] as String;
      if (k.startsWith('nota_coment_')) expect(aj['valor'], '{}');
    }
  });

  test('borrar un curso limpia los ajustes de sus columnas', () async {
    final db = KipuDb(NativeDatabase.memory());
    addTearDown(db.close);
    await cargarDatosDeEjemplo(db);
    final cols = await db.select(db.registroColumnas).get();
    final curso = cols.first.cursoId;
    final ids = {
      for (final c in cols)
        if (c.cursoId == curso) c.id,
    };
    for (final id in ids) {
      await db.guardarAjuste('nota_coment_$id', '{}');
    }
    await db.borrarCurso(curso);
    final quedan = await db.select(db.ajustes).get();
    for (final a in quedan) {
      for (final p in const [
        'columna_cfg_',
        'nota_coment_',
        'calculo_manual_',
        'instrumento_col_',
        'instrumento_marcas_',
      ]) {
        if (a.clave.startsWith(p)) {
          expect(ids.contains(int.parse(a.clave.substring(p.length))), isFalse);
        }
      }
    }
  });
}
