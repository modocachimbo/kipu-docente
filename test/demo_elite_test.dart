import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:kipu/data/columnas_db.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/evaluacion_db.dart';

void main() {
  test('Elite School usa todas las funciones del registro', () async {
    final db = KipuDb(NativeDatabase.memory());
    addTearDown(db.close);
    await cargarDatosDeEjemplo(db);

    final elite = (await db.verCursos().first)
        .where((c) => c.colegio.nombre == 'Elite School')
        .toList();
    expect(elite, hasLength(3));
    final curso = elite.first.curso.id;
    final cols =
        await (db.select(db.registroColumnas)
              ..where((c) => c.cursoId.equals(curso))
              ..orderBy([
                (c) => OrderingTerm.asc(c.periodo),
                (c) => OrderingTerm.asc(c.orden),
              ]))
            .get();
    final notas = await db.select(db.registroNotas).get();
    Map<int, String> de(int col) => {
      for (final n in notas)
        if (n.columnaId == col) n.estudianteId: n.valor,
    };
    final ultimo = cols.map((c) => c.periodo).reduce((a, b) => a > b ? a : b);
    for (var p = 1; p <= ultimo; p++) {
      final delP = cols.where((c) => c.periodo == p).toList();
      final prom = delP.firstWhere((c) => c.codigo == 'Prom.');
      expect(prom.fijada, isTrue);
      final cfg = await db.leerConfigColumna(prom.id);
      expect(cfg.calculo!.porGrupos, isTrue);
      expect(cfg.bloqueada, p < ultimo);
      final niv = delP.firstWhere((c) => c.codigo == 'Niv.');
      expect(de(prom.id), isNotEmpty);
      expect(de(niv.id), isNotEmpty);
      final eb = delP.where((c) => c.codigo == 'EB').firstOrNull;
      final ebr = delP.where((c) => c.codigo == 'EBR').firstOrNull;
      if (eb != null && ebr != null) {
        expect(delP.indexOf(ebr), delP.indexOf(eb) + 1);
        expect(de(ebr.id), isNotEmpty);
      }
    }
    final conRubrica = await db.verInstrumentosDeColumnas().first;
    expect(
      conRubrica.keys.where((id) => cols.any((c) => c.id == id)),
      isNotEmpty,
    );
    expect(await db.select(db.clasesDiario).get(), isNotEmpty);
    expect(
      (await db.select(db.eventos).get()).where((e) => e.repetir != null),
      isNotEmpty,
    );
    final est = await db.select(db.estudiantes).get();
    expect(est.where((e) => e.apoderado2 != null), isNotEmpty);
    expect(est.where((e) => e.hasta != null), hasLength(1));
  });
}
