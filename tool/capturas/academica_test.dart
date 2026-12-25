import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show debugDisableShadows;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/cuenta.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/competencias.dart';
import 'package:kipu/screens/config_academica.dart';
import 'package:kipu/theme.dart';
import 'package:kipu/widgets/elegir_cumple.dart';

Future<void> _fuentes() async {
  final f = FontLoader('Outfit');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
  }
  await f.load();
  final m = FontLoader('MaterialIcons');
  m.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await m.load();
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

Future<void> _preparar(WidgetTester t, Size s, double dpr) async {
  t.view.physicalSize = s * dpr;
  t.view.devicePixelRatio = dpr;
  addTearDown(t.view.reset);
  debugDisableShadows = false;
  addTearDown(() => debugDisableShadows = true);
  await t.runAsync(() async {
    app.db = KipuDb(NativeDatabase.memory());
    await cargarDatosDeEjemplo(app.db);
    await app.db.entrarConProveedor(
      proveedor: 'google',
      correo: 'lucia.ramos@gmail.com',
      nombre: 'Lucía Ramos Flores',
    );
    await app.db.guardarPerfil(
      nombre: 'Lucía Ramos Flores',
      genero: 'profesora',
      lugar: 'Huacho, Perú',
      cumple: DateTime(anioSinDar, 3, 14),
      celular: '987 654 321',
    );
    await app.db.guardarProfesional(
      especialidad: 'Ciencia y Tecnología',
      nivel: 'Secundaria',
      dni: '',
      experiencia: '8',
    );
  });
}

Future<void> _ver(WidgetTester t, Widget w) async {
  await t.runAsync(() async {
    await t.pumpWidget(_app(w));
    for (final img in ['assets/img/profesor.png', 'assets/img/profesora.png']) {
      await precacheImage(AssetImage(img), t.element(find.byType(MaterialApp)));
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });
  await t.pump(const Duration(seconds: 1));
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await t.pump(const Duration(seconds: 1));
}

Future<void> _cerrar(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

Future<void> _foto(WidgetTester t, String nombre) async {
  await t.pump();
  await t.pump(const Duration(seconds: 1));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('$nombre.png'));
}

Future<void> _tocar(WidgetTester t, String texto) async {
  await t.ensureVisible(find.text(texto).last);
  await t.pump();
  await t.tap(find.text(texto).last);
  await t.pump();
  await t.pump(const Duration(seconds: 1));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    await initializeDateFormatting('es_PE');
    await initializeDateFormatting('es');
    await _fuentes();
  });

  for (final (nombre, tam, dpr) in [
    ('pc', const Size(1280, 900), 1.0),
    ('celular', const Size(390, 844), 2.0),
  ]) {
    testWidgets('academica $nombre', (t) async {
      await _preparar(t, tam, dpr);
      await _ver(t, const ConfigAcademicaPantalla());
      await _foto(t, 'academica-$nombre');
      await _tocar(t, 'Año escolar');
      await _foto(t, 'academica-$nombre-anio');
      await t.tapAt(const Offset(5, 5));
      await t.pump(const Duration(seconds: 1));
      await _tocar(t, 'Periodos');
      await _foto(t, 'academica-$nombre-periodos');
      await _tocar(t, 'Trimestres');
      await _tocar(t, 'Repartir el año en 3 trimestres');
      await _foto(t, 'academica-$nombre-periodos-repartir');
      await t.tapAt(const Offset(5, 5));
      await t.pump(const Duration(seconds: 1));
      await _tocar(t, 'Escalas de calificación');
      await _foto(t, 'academica-$nombre-escalas');
      await _tocar(t, 'Nueva escala');
      await t.enterText(find.byType(TextFormField).at(0), 'Conceptos');
      await t.enterText(
        find.byType(TextFormField).at(1),
        'Excelente, Bueno, Regular, En proceso',
      );
      await _foto(t, 'academica-$nombre-nueva-escala');
      await t.tapAt(const Offset(5, 5));
      await t.pump(const Duration(seconds: 1));
      await t.tapAt(const Offset(5, 5));
      await t.pump(const Duration(seconds: 1));
      await _tocar(t, 'Promedio y redondeo');
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await _foto(t, 'academica-$nombre-promedio');
      await _cerrar(t);
    });
    testWidgets('competencias $nombre', (t) async {
      await _preparar(t, tam, dpr);
      await _ver(t, const PantallaCompetencias(curriculo: 'CNEB'));
      await _foto(t, 'competencias-$nombre-inicio');
      await _tocar(
        t,
        'Indaga mediante métodos científicos para construir sus conocimientos',
      );
      await _foto(t, 'competencias-$nombre');
      await _cerrar(t);
    });
  }
}
