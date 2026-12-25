import 'dart:convert';
// Capturas de Mi perfil (no es una prueba normal).
// Se generan con: flutter test tool/capturas/mi_perfil_test.dart --update-goldens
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
import 'package:kipu/screens/cuenta.dart';
import 'package:kipu/theme.dart';
import 'package:kipu/widgets/elegir_cumple.dart';
import 'package:kipu/widgets/firma.dart';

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
    await app.db.cambiarClave(actual: '', nueva: 'secreta1');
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

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    await initializeDateFormatting('es_PE');
    await initializeDateFormatting('es');
    await _fuentes();
  });

  testWidgets('pc', (t) async {
    await _preparar(t, const Size(1366, 1180), 2);
    await _ver(t, const MiCuenta());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('mi-perfil-pc.png'),
    );
    await _cerrar(t);
  });
  testWidgets('celular', (t) async {
    await _preparar(t, const Size(390, 1500), 2);
    await _ver(t, const MiCuenta());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('mi-perfil-celular.png'),
    );
    await _cerrar(t);
  });
  testWidgets('cancelar el cierre de sesión deja en el perfil', (t) async {
    await _preparar(t, const Size(1366, 1180), 1);
    await _ver(
      t,
      Scaffold(
        body: Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.push(
              c,
              MaterialPageRoute<void>(builder: (_) => const MiCuenta()),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    Future<void> esperar() async {
      for (var i = 0; i < 4; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await t.pump(const Duration(milliseconds: 400));
      }
    }

    await t.tap(find.text('abrir'));
    await esperar();
    await t.tap(find.text('Cerrar sesión'));
    await esperar();
    await t.tap(find.text('Cancelar'));
    await esperar();
    expect(find.text('Mi perfil'), findsOneWidget);
    await _cerrar(t);
  });
  testWidgets('menu', (t) async {
    await _preparar(t, const Size(1000, 560), 1);
    await _ver(
      t,
      Scaffold(
        body: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Builder(
              builder: (c) => TextButton(
                onPressed: () => abrirMenuCuenta(c),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('mi-perfil-menu.png'),
    );
    await _cerrar(t);
  });
  testWidgets('cumple', (t) async {
    await _preparar(t, const Size(700, 900), 1);
    await _ver(
      t,
      Scaffold(
        body: Builder(
          builder: (c) => TextButton(
            onPressed: () => elegirCumple(c, DateTime(anioSinDar, 3, 14)),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('mi-perfil-cumple.png'),
    );
    await _cerrar(t);
  });
  testWidgets('firma', (t) async {
    await _preparar(t, const Size(800, 620), 1);
    await _ver(
      t,
      Scaffold(
        body: Builder(
          builder: (c) => TextButton(
            onPressed: () => editarFirma(c),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    // Una firma de ejemplo.
    final lienzo = t.getRect(find.text('Firma aquí')).inflate(120);
    final g = await t.startGesture(lienzo.centerLeft + const Offset(60, 10));
    for (var i = 0; i <= 60; i++) {
      final x = 60 + i * 5.0;
      final y = 10 - 22 * (i % 12 < 6 ? (i % 6) / 6 : 1 - (i % 6) / 6);
      await g.moveTo(lienzo.centerLeft + Offset(x, y));
    }
    await g.up();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('mi-perfil-firma.png'),
    );
    await _cerrar(t);
  });
  testWidgets('nombre firma', (t) async {
    await _preparar(t, const Size(390, 1500), 2);
    await _ver(t, const MiCuenta());
    await t.ensureVisible(find.text('Así sale en tus PDF'));
    await t.pump();
    await t.tap(find.text('Así sale en tus PDF'));
    for (var i = 0; i < 4; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Lic.'));
    await t.pump();
    await t.tap(find.text('Otro').last);
    await t.pump();
    final campos = find.byType(TextField);
    await t.enterText(campos.at(campos.evaluate().length - 2), 'Bióloga');
    await t.enterText(campos.last, '45678912');
    await t.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('mi-perfil-pie-firma.png'),
    );
    await _cerrar(t);
  });
  testWidgets('cancelar el pie de firma no pierde la firma', (t) async {
    await _preparar(t, const Size(390, 1500), 2);
    final png = Uint8List.fromList(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      ),
    );
    await t.runAsync(() => app.db.guardarFirma(png));
    await _ver(t, const MiCuenta());
    Future<void> tocar(String texto) async {
      await t.ensureVisible(find.text(texto).last);
      await t.pump();
      await t.tap(find.text(texto).last);
      for (var i = 0; i < 4; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await t.pump(const Duration(milliseconds: 300));
      }
    }

    await tocar('Así sale en tus PDF');
    await tocar('Quitar');
    expect(find.text('Agregar firma'), findsOneWidget);
    await tocar('Cancelar');
    final firma = await t.runAsync(() => app.db.verFirma().first);
    expect(firma, png);
    await _cerrar(t);
  });
}
