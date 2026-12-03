// Capturas de la hoja «Conducta» del registro (no es una prueba normal).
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
import 'package:kipu/screens/registro.dart';
import 'package:kipu/theme.dart';

Future<void> _fuentes() async {
  final f = FontLoader('Outfit');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
  }
  await f.load();
}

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
  late CursoConColegio curso;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('es_PE');
    await _fuentes();
  });

  // Cierra la pantalla para que no queden tareas pendientes.
  Future<void> cerrar(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> abrirHoja(WidgetTester t) async {
    t.view.physicalSize = const Size(412, 915) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      final cursos = await app.db.verCursos().first;
      curso = cursos.firstWhere((c) => c.totalEstudiantes > 0);
    });
    await t.pumpWidget(_app(RegistroCurso(datos: curso)));
    for (var i = 0; i < 20; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await t.pump();
    }
    // Chip de conducta de la primera fila del registro.
    await t.tap(find.byTooltip('Conducta de hoy').first);
    for (var i = 0; i < 10; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('hoja de conducta', (t) async {
    await abrirHoja(t);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('5-conducta.png'),
    );
    await cerrar(t);
  });

  testWidgets('historial de conducta al tocar el chip', (t) async {
    await abrirHoja(t);
    await t.tap(find.byTooltip('Ver historial'));
    for (var i = 0; i < 5; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byTooltip('Ocultar historial'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('6-conducta-historial.png'),
    );
    await cerrar(t);
  });
}
