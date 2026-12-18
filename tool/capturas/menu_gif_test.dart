// Cuadros para un GIF del menú lateral (no es una prueba normal).
// flutter test tool/capturas/menu_gif_test.dart  →  /tmp/menu_gif/*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/cuenta.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/shell.dart';
import 'package:kipu/theme.dart';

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

final _marco = GlobalKey();
var _n = 0;
final _raton = StringBuffer();
Offset _pos = const Offset(700, 400);

Future<void> _cuadro(WidgetTester t) async {
  await t.runAsync(() async {
    final b = _marco.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage();
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    final nombre = (_n++).toString().padLeft(4, '0');
    await File('/tmp/menu_gif/$nombre.png').writeAsBytes(png!.buffer.asUint8List());
    _raton.writeln('$nombre ${_pos.dx} ${_pos.dy}');
  });
}

/// Avanza [ms] de animación guardando un cuadro cada 80 ms.
Future<void> _esperar(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 80; i++) {
    await t.pump(const Duration(milliseconds: 80));
    await _cuadro(t);
  }
}

Future<void> _mover(WidgetTester t, TestGesture g, Offset a, {int pasos = 6}) async {
  final desde = _pos;
  for (var i = 1; i <= pasos; i++) {
    final c = Curves.easeInOut.transform(i / pasos);
    _pos = Offset.lerp(desde, a, c)!;
    await g.moveTo(_pos);
    await t.pump(const Duration(milliseconds: 80));
    await _cuadro(t);
  }
}

Future<void> _clic(WidgetTester t, TestGesture g) async {
  await g.down(_pos);
  await t.pump(const Duration(milliseconds: 60));
  await g.up();
}

Offset _centro(WidgetTester t, Finder f) => t.getCenter(f.first);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    await initializeDateFormatting('es_PE');
    await _fuentes();
    Directory('/tmp/menu_gif').createSync(recursive: true);
  });

  testWidgets('menu', (t) async {
    t.view.physicalSize = const Size(1366, 768);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      await app.db.guardarPerfil(
        nombre: 'Lucía Ramos Flores',
        genero: 'profesora',
        lugar: 'Huacho',
      );
      await t.pumpWidget(
        RepaintBoundary(
          key: _marco,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: kipuTema(),
            locale: const Locale('es', 'PE'),
            supportedLocales: const [Locale('es', 'PE')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const Shell(),
          ),
        ),
      );
      for (final img in ['assets/img/profesor.png', 'assets/img/profesora.png']) {
        await precacheImage(AssetImage(img), t.element(find.byType(Shell)));
      }
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await t.pump(const Duration(seconds: 1));
    final g = await t.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: _pos);
    await _esperar(t, 800);

    Future<void> ir(String titulo, {int quieto = 1100}) async {
      await _mover(t, g, _centro(t, find.text(titulo)) - const Offset(40, 0));
      await _esperar(t, 240);
      await _clic(t, g);
      for (var i = 0; i < 4; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
        await t.pump(const Duration(milliseconds: 80));
      }
      await _esperar(t, quieto);
    }

    for (final s in ['Mis cursos', 'Asistencia', 'Horario', 'Reportes', 'Mi diario', 'Planificación']) {
      await ir(s);
    }
    // Plegar el menú.
    await _mover(t, g, _centro(t, find.byTooltip('Plegar menú')));
    await _esperar(t, 240);
    await _clic(t, g);
    await _esperar(t, 700);
    // Pasear por los íconos (sale el nombre).
    for (final y in [172.0, 224.0, 276.0]) {
      await _mover(t, g, Offset(42, y), pasos: 4);
      await _esperar(t, 700);
    }
    // Volver a Inicio desde el ícono.
    await _mover(t, g, const Offset(42, 120), pasos: 4);
    await _clic(t, g);
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await t.pump(const Duration(milliseconds: 80));
    }
    await _esperar(t, 900);
    // Abrir el menú otra vez.
    await _mover(t, g, _centro(t, find.byTooltip('Abrir menú')));
    await _esperar(t, 200);
    await _clic(t, g);
    await _esperar(t, 1200);
    File('/tmp/menu_gif/raton.txt').writeAsStringSync(_raton.toString());
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
