// Capturas de las reuniones con la familia: citación y acta.
// Se generan con: flutter test tool/capturas --update-goldens
import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/academico.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/reuniones.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/diario.dart';
import 'package:kipu/screens/ficha_estudiante.dart';
import 'package:kipu/screens/reunion_exportar.dart';
import 'package:kipu/theme.dart';

Widget _app(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: kipuTema(),
  locale: const Locale('es', 'PE'),
  supportedLocales: const [Locale('es', 'PE')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: home,
);

void main() {
  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('es_PE');
    final f = FontLoader('Outfit');
    for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
    }
    await f.load();
  });

  Future<void> esperar(WidgetTester t, [int veces = 14]) async {
    for (var i = 0; i < veces; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  String dia(int n) => claveFecha(DateTime.now().add(Duration(days: n)));

  /// Abre Mi diario › Reuniones con una citación, una sin acta y una ausencia.
  Future<CursoConColegio> abrir(WidgetTester t, Size tam, double dpr) async {
    debugDisableShadows = false;
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    late CursoConColegio curso;
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      curso = (await app.db.verCursos().first).firstWhere(
        (c) => c.colegio.nombre == 'I.E. Nikola Tesla',
      );
      final l = await app.db.verEstudiantes(curso.curso.id).first;
      for (final (i, d, estado) in [
        (0, 3, EstadoReunion.citada),
        (4, -2, EstadoReunion.citada),
        (8, -5, EstadoReunion.noAsistio),
      ]) {
        await app.db.guardarReunion(
          AnecdotasCompanion(
            estudianteId: Value(l[i].id),
            fecha: Value(dia(d)),
            categoria: const Value('reunion'),
            texto: Value(motivosCitacion[i % 3].$2),
            apoderado: Value(l[i].apoderado),
          ),
          DatosReunion(estado: estado, hora: '16:00', lugar: 'Aula 3.° B'),
          titulo: 'Citación',
          cursoId: l[i].cursoId,
        );
      }
    });
    await t.pumpWidget(_app(const Scaffold(body: PantallaDiario())));
    await esperar(t, 20);
    await t.ensureVisible(find.text('Reuniones'));
    await t.tap(find.text('Reuniones'));
    await esperar(t, 8);
    return curso;
  }

  Future<void> foto(WidgetTester t, String nombre) async {
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('reunion-$nombre.png'),
    );
    debugDisableShadows = false;
  }

  Future<void> cerrar(WidgetTester t) async {
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  for (final (n, tam, dpr) in [
    ('pc', const Size(1440, 900), 1.5),
    ('celular', const Size(390, 844), 2.0),
    ('angosto', const Size(320, 640), 1.0),
  ]) {
    testWidgets('reuniones $n', (t) async {
      await abrir(t, tam, dpr);
      expect(t.takeException(), isNull);
      await foto(t, 'lista-$n');
      // La citación que viene abre en «Citación».
      await t.tap(find.text('Citada'));
      await esperar(t, 6);
      expect(find.text('Guardar citación'), findsOneWidget);
      expect(t.takeException(), isNull);
      await foto(t, 'citacion-$n');
      // El acta no acepta una fecha que no llega.
      await t.tap(find.text('Acta'));
      await esperar(t, 3);
      await t.ensureVisible(find.text('Guardar acta'));
      await t.tap(find.text('Guardar acta'));
      await esperar(t, 4);
      expect(find.textContaining('todavía no llega'), findsOneWidget);
      await t.ensureVisible(find.byTooltip('Cerrar'));
      await t.tap(find.byTooltip('Cerrar'));
      await esperar(t, 6);
      // La que ya pasó abre en el acta.
      await t.tap(find.text('Falta el acta'));
      await esperar(t, 6);
      await t.ensureVisible(find.text('Revisar cuaderno'));
      await t.tap(find.text('Revisar cuaderno'));
      await t.pump();
      await t.ensureVisible(find.text('Trabajos pendientes'));
      await t.tap(find.text('Trabajos pendientes'));
      await esperar(t, 3);
      expect(t.takeException(), isNull);
      await foto(t, 'acta-$n');
      await t.ensureVisible(find.text('Guardar acta'));
      await esperar(t, 3);
      await foto(t, 'acta-abajo-$n');
      await t.tap(find.text('Guardar acta'));
      await esperar(t, 10);
      expect(find.text('Falta el acta'), findsNothing);
      // No asistió: se puede citar otra vez con el mismo motivo.
      await t.scrollUntilVisible(
        find.text('No asistió'),
        80,
        scrollable: find.byType(Scrollable).last,
      );
      await esperar(t, 2);
      await t.tap(find.text('No asistió'));
      await esperar(t, 6);
      await t.ensureVisible(find.text('Citar otra vez'));
      await t.tap(find.text('Citar otra vez'));
      await esperar(t, 10);
      expect(find.text('Guardar citación'), findsOneWidget);
      expect(find.text(motivosCitacion[2].$2), findsWidgets);
      await t.ensureVisible(find.text('Guardar citación'));
      await t.tap(find.text('Guardar citación'));
      await esperar(t, 10);
      // La lista quedó bajada: se vuelve arriba.
      await t.drag(find.byType(Scrollable).last, const Offset(0, 600));
      await esperar(t, 4);
      expect(find.text('Citada'), findsNWidgets(2));
      await cerrar(t);
    });
  }

  for (final (n, tam, dpr) in [
    ('pc', const Size(1440, 900), 1.5),
    ('celular', const Size(390, 844), 2.0),
  ]) {
    testWidgets('ficha $n', (t) async {
      final c = await abrir(t, tam, dpr);
      late Estudiante e;
      await t.runAsync(
        () async => e = (await app.db.verEstudiantes(c.curso.id).first).first,
      );
      await t.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (x) => TextButton(
                onPressed: () => abrirFicha(
                  x,
                  datos: c,
                  estudiante: e,
                  periodo: 1,
                  periodos: periodosDe('bimestre'),
                  color: const Color(0xFF2F7BFF),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('abrir'));
      await esperar(t, 16);
      await t.ensureVisible(find.text('Citar'));
      await esperar(t, 4);
      expect(find.text('Citada'), findsOneWidget);
      expect(t.takeException(), isNull);
      await foto(t, 'ficha-$n');
      await cerrar(t);
    });
  }

  // Los PDF quedan en /tmp para mirarlos.
  testWidgets('pdf', (t) async {
    await t.runAsync(() async {
      ReunionPdf r({bool vino = true, bool lleno = true}) => ReunionPdf(
        colegio: 'I.E. Nikola Tesla',
        ugel: '09 Huaura',
        curso: 'Química',
        grado: '3.° B · Secundaria',
        estudiante: 'Chávez Palomino, Ariana',
        apoderado: 'Rosa Palomino (Madre)',
        fecha: DateTime(2027, 3, 18),
        hora: '16:00',
        lugar: 'Sala de profesores',
        motivo: motivosCitacion.first.$2,
        conversado: lleno
            ? 'La madre cuenta que estudia sola por las tardes. Se revisaron '
                  'las notas del bimestre y los trabajos que faltan.'
            : '',
        acuerdos: lleno ? [for (final a in acuerdosFrecuentes) a.$2] : const [],
        seguimiento: lleno ? DateTime(2027, 4, 15) : null,
        vino: vino,
        docente: 'Lucía Ramos',
      );
      File('/tmp/citacion.pdf').writeAsBytesSync(await pdfCitacion(r()));
      File('/tmp/acta.pdf').writeAsBytesSync(await pdfActa(r()));
      File('/tmp/acta-vacia.pdf')
          .writeAsBytesSync(await pdfActa(r(lleno: false)));
      File('/tmp/no-vino.pdf').writeAsBytesSync(await pdfActa(r(vino: false)));
    });
  });
}
