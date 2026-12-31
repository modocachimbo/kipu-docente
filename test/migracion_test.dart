import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kipu/data/database.dart';

void main() {
  test('actualiza desde un APK antiguo sin repetir tablas ni columnas', () async {
    // Toma cómo se crean las tablas de la versión 1.
    final nueva = KipuDb(NativeDatabase.memory());
    final sql = await nueva
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE type = 'table' "
          "AND name IN ('ajustes', 'colegios', 'cursos', 'estudiantes')",
        )
        .map((f) => f.read<String>('sql'))
        .get();
    await nueva.close();
    expect(sql, hasLength(4));

    // Base «vieja»: solo esas tablas y marcada como versión 1.
    final db = KipuDb(NativeDatabase.memory(setup: (raw) {
      for (final s in sql) {
        raw.execute(s);
      }
      raw.execute('PRAGMA user_version = 1');
    }));
    final tablas = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .map((f) => f.read<String>('name'))
        .get();
    expect(
      tablas,
      containsAll(['asistencias', 'eventos', 'registro_columnas', 'sesiones']),
    );
    final version = await db
        .customSelect('PRAGMA user_version')
        .map((f) => f.read<int>('user_version'))
        .getSingle();
    expect(version, db.schemaVersion);
    await db.close();
  });

  test('de la versión 14 a la 15: los cursos reciben su año', () async {
    final nueva = KipuDb(NativeDatabase.memory());
    final sql = await nueva
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite_%'",
        )
        .map((f) => f.read<String>('sql'))
        .get();
    await nueva.close();
    final db = KipuDb(NativeDatabase.memory(setup: (raw) {
      for (final s in sql) {
        raw.execute(s);
      }
      raw.execute('ALTER TABLE cursos DROP COLUMN anio');
      raw.execute("INSERT INTO colegios (id, nombre) VALUES (1, 'I.E. Uno')");
      raw.execute(
        'INSERT INTO cursos (colegio_id, nivel, grado, seccion, nombre, creado) '
        "VALUES (1, 'Secundaria', '3.° año', 'B', 'Química', "
        "CAST(strftime('%s', '2026-04-10') AS INTEGER))",
      );
      raw.execute('PRAGMA user_version = 14');
    }));
    expect((await db.verCursos().first).single.curso.anio, 2026);
    expect((await db.verAnios().first).activo, 2026);
    await db.close();
  });
}
