// Capturas de la tarjeta «Mi calendario» (no es una prueba normal).
// Se generan con: flutter test tool/capturas/calendario_test.dart --update-goldens
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show debugDisableShadows;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/inicio.dart' show MiCalendario, relojClases;
import 'package:kipu/theme.dart';

Future<void> _fuentes() async {
  final f = FontLoader('Outfit');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
  }
  await f.load();
}

Widget _app(double ancho) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: kipuTema(),
  locale: const Locale('es', 'PE'),
  supportedLocales: const [Locale('es', 'PE')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(
    backgroundColor: KipuColores.fondo,
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SizedBox(width: ancho, child: const MiCalendario()),
      ),
    ),
  ),
);

Future<void> _espera(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await t.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _foto(
  WidgetTester t,
  Size s,
  double ancho,
  String nombre, {
  bool conEventos = true,
  bool mes = false,
}) async {
  t.view.physicalSize = s * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  debugDisableShadows = false;
  addTearDown(() => debugDisableShadows = true);
  await t.runAsync(() async {
    app.db = KipuDb(NativeDatabase.memory());
    await cargarDatosDeEjemplo(app.db);
    await app.db.delete(app.db.eventos).go();
    if (conEventos) {
      for (final (h, titulo, tipo, et) in [
        ('08:00', 'Entrega de notas del bimestre', 'entrega', '3° A'),
        ('11:30', 'Reunión con padres de familia', 'reunion', 'Aula 12'),
        ('15:00', 'Examen de Matemática', 'examen', '2° B'),
        (null, 'Día del logro', 'actividad', null),
      ]) {
        await app.db
            .into(app.db.eventos)
            .insert(
              EventosCompanion.insert(
                fecha: '2026-12-18',
                hora: Value(h),
                titulo: titulo,
                tipo: Value(tipo),
                etiqueta: Value(et),
              ),
            );
      }
      await app.db
          .into(app.db.eventos)
          .insert(
            EventosCompanion.insert(
              fecha: '2026-12-16',
              titulo: 'Tarea',
              tipo: const Value('tarea'),
            ),
          );
    }
    await t.pumpWidget(_app(ancho));
  });
  await _espera(t);
  if (mes) {
    await t.tap(find.text('Diciembre 2026'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(nombre));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    relojClases = () => DateTime(2026, 12, 18, 10, 20);
    await initializeDateFormatting('es_PE');
    await initializeDateFormatting('en_US');
    await _fuentes();
  });

  testWidgets(
    'celular',
    (t) => _foto(t, const Size(390, 640), 358, 'calendario-celular.png'),
  );
  testWidgets(
    'pc',
    (t) => _foto(t, const Size(640, 640), 560, 'calendario-pc.png'),
  );
  testWidgets(
    'vacio',
    (t) => _foto(
      t,
      const Size(390, 560),
      358,
      'calendario-vacio.png',
      conEventos: false,
    ),
  );
  testWidgets(
    'mes',
    (t) => _foto(t, const Size(390, 640), 358, 'calendario-mes.png', mes: true),
  );
}
