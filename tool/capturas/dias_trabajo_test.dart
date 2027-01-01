import 'dart:io';
// Capturas de los días trabajados.
// Se generan con: flutter test tool/capturas --update-goldens

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/dias_trabajo.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/diario.dart';
import 'package:kipu/screens/dias_trabajo_exportar.dart';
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

  Future<void> esperar(WidgetTester t, [int veces = 6]) async {
    for (var i = 0; i < veces; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<CursoConColegio> preparar(WidgetTester t, Size tam, double dpr) async {
    debugDisableShadows = false;
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    late CursoConColegio c;
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      c = (await app.db.verCursos().first).firstWhere(
        (c) => c.colegio.nombre == 'I.E. Nikola Tesla',
      );
      // Dos días de noviembre sin registro: faltan confirmar.
      for (final f in ['2026-11-10', '2026-11-19']) {
        await app.db.customStatement(
          'DELETE FROM asistencias WHERE fecha = ?',
          [f],
        );
        await app.db.customStatement(
          'DELETE FROM clases_diario WHERE fecha = ?',
          [f],
        );
      }
    });
    return c;
  }

  Future<void> foto(WidgetTester t, String nombre) async {
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('trabajo-$nombre.png'),
    );
    debugDisableShadows = false;
  }

  Future<void> tocar(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await esperar(t, 2);
    await t.tap(f);
    await esperar(t);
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
    testWidgets('días trabajados $n', (t) async {
      final c = await preparar(t, tam, dpr);
      await t.pumpWidget(_app(const Scaffold(body: PantallaDiario())));
      await esperar(t, 16);
      await tocar(t, find.text('Días trabajados'));
      // Los datos de ejemplo son del año escolar 2026.
      final hoy = DateTime.now();
      for (var k = (hoy.year - 2026) * 12 + hoy.month - 11; k > 0; k--) {
        await t.tap(find.byTooltip('Mes anterior'));
        await esperar(t, 3);
      }
      expect(find.text('Noviembre 2026'), findsOneWidget);
      await foto(t, 'mes-$n');
      if (n != 'pc') {
        await t.drag(find.text('Elite School').first, const Offset(-600, 0));
        await esperar(t, 3);
      }
      await tocar(t, find.text('I.E. Nikola Tesla').first);
      await foto(t, 'colegio-$n');
      // Se confirma un día que no tenía registro.
      await tocar(t, find.text('10').first);
      expect(find.text('Martes 10 de noviembre'), findsOneWidget);
      await tocar(t, find.text('Sí trabajé'));
      await t.enterText(find.byKey(Key('horas-${c.colegio.id}')), 'x');
      await tocar(t, find.text('Guardar'));
      expect(find.text('Ej.: 4:30'), findsOneWidget);
      await t.enterText(find.byKey(Key('horas-${c.colegio.id}')), '3:30');
      await t.enterText(find.byKey(Key('nota-${c.colegio.id}')), 'Reemplazo');
      await esperar(t, 2);
      await foto(t, 'dia-$n');
      await tocar(t, find.text('Guardar'));
      final l = (await t.runAsync(
        () => app.db
            .verDiasTrabajo(DateTime(2026, 11), DateTime(2026, 11, 30))
            .first,
      ))![c.colegio.id]!;
      expect(l[9].trabajado, isTrue);
      expect(l[9].minutos, 210);
      // Diciembre: feriados solos y un permiso a mano.
      await t.ensureVisible(find.byTooltip('Mes siguiente'));
      await tocar(t, find.byTooltip('Mes siguiente'));
      await tocar(t, find.text('10').first);
      await tocar(t, find.text('No trabajé'));
      await tocar(t, find.text('Permiso'));
      await t.enterText(find.byKey(Key('nota-${c.colegio.id}')), 'Trámite');
      await esperar(t, 2);
      await foto(t, 'motivo-$n');
      await tocar(t, find.text('Guardar'));
      await esperar(t, 16);
      await t.ensureVisible(find.byTooltip('Mes siguiente'));
      await esperar(t, 2);
      // La pantalla se actualiza sola al guardar.
      // (En 320 px el resumen queda más abajo.)
      if (n != 'angosto') {
        expect(find.textContaining('9 días'), findsOneWidget);
      }
      await foto(t, 'feriados-$n');
      final dic = (await t.runAsync(
        () => app.db
            .verDiasTrabajo(DateTime(2026, 12), DateTime(2026, 12, 31))
            .first,
      ))![c.colegio.id]!;
      expect(dic[7].motivo, 'feriado');
      expect(dic[9].textoMotivo, 'Permiso: Trámite');
      if (n == 'pc') {
        await t.runAsync(() async {
          File('/tmp/trabajo.pdf').writeAsBytesSync(
            await pdfDiasTrabajo(
              colegio: c.colegio.nombre,
              mes: DateTime(2026, 12),
              dias: dic,
              docente: 'Lucía Ramos',
            ),
          );
        });
      }
      await cerrar(t);
    });
  }
}
