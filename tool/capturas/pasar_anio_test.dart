// Capturas de «Pasar al año siguiente» en Mis cursos.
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
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/cursos.dart';
import 'package:kipu/theme.dart';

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

  Future<void> esperar(WidgetTester t, [int veces = 10]) async {
    for (var i = 0; i < veces; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (n, tam, dpr) in [
    ('pc', const Size(1440, 900), 1.5),
    ('celular', const Size(390, 844), 2.0),
  ]) {
    testWidgets('pasar de año $n', (t) async {
      debugDisableShadows = false;
      t.view.physicalSize = tam * dpr;
      t.view.devicePixelRatio = dpr;
      addTearDown(t.view.reset);
      late int anio;
      await t.runAsync(() async {
        app.db = KipuDb(NativeDatabase.memory());
        await cargarDatosDeEjemplo(app.db);
        anio = (await app.db.verAnios().first).activo;
      });
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: kipuTema(),
          locale: const Locale('es', 'PE'),
          supportedLocales: const [Locale('es', 'PE')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const MisCursos(),
        ),
      );
      await esperar(t, 16);
      Future<void> foto(String x) async {
        debugDisableShadows = false;
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('anio-$n-$x.png'),
        );
      }

      await foto('cursos');
      await t.tap(find.byTooltip('Año escolar'));
      await esperar(t, 5);
      await foto('menu');
      await t.tap(find.text('Pasar al año ${anio + 1}').last);
      await esperar(t);
      await foto('ventana');
      final pasan = find.textContaining('Pasan los').first;
      await t.ensureVisible(pasan);
      await t.tap(pasan);
      await esperar(t, 5);
      await t.tap(find.byType(CheckboxListTile).at(1));
      await esperar(t, 3);
      await foto('estudiantes');
      await t.tap(find.textContaining(RegExp(r'^Pasan \d+$')));
      await esperar(t, 5);
      expect(find.textContaining(RegExp(r'^Pasan \d+ de')), findsOneWidget);
      final crear = find.textContaining(RegExp(r'^Crear \d+ curso'));
      await t.ensureVisible(crear);
      await esperar(t, 3);
      await t.tap(crear);
      await esperar(t, 40);
      expect(find.textContaining('Año ${anio + 1} listo'), findsOneWidget);
      await foto('listo');
      await t.runAsync(() => app.db.guardarAjuste('anio_activo', '$anio'));
      await esperar(t);
      expect(find.text('Estás viendo el año $anio'), findsOneWidget);
      await foto('anterior');
      // «Deshacer» se puede tocar y quita el año nuevo.
      await t.tap(find.text('Deshacer'));
      await esperar(t, 14);
      final a = await t.runAsync(() => app.db.verAnios().first);
      expect(a!.anios, [anio]);
      expect(t.takeException(), isNull);
      debugDisableShadows = true;
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    });
  }
}
