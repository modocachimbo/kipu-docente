// Capturas del registro de Elite School con todo (no es una prueba normal).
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
  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('es_PE');
    await _fuentes();
  });

  Future<void> esperar(WidgetTester t, [int veces = 20]) async {
    for (var i = 0; i < veces; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> abrirElite(WidgetTester t, Size tam, double dpr) async {
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    late CursoConColegio curso;
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      final cursos = await app.db.verCursos().first;
      curso = cursos.firstWhere((c) => c.colegio.nombre == 'Elite School');
    });
    await t.pumpWidget(_app(RegistroCurso(datos: curso)));
    await esperar(t);
  }

  Future<void> cerrar(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('registro del bimestre en curso (computadora)', (t) async {
    await abrirElite(t, const Size(1366, 820), 1.5);
    await t.tap(find.text('4.°').first);
    await esperar(t);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('7-elite-registro.png'),
    );
    await cerrar(t);
  });

  testWidgets('bimestre cerrado con recuperación (computadora)', (t) async {
    await abrirElite(t, const Size(1366, 820), 1.5);
    await t.tap(find.text('3.°').first);
    await esperar(t);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('8-elite-bimestre-cerrado.png'),
    );
    await cerrar(t);
  });

  testWidgets('registro en el celular', (t) async {
    await abrirElite(t, const Size(412, 915), 2);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('9-elite-celular.png'),
    );
    await cerrar(t);
  });
}
