// Capturas de pantalla de «Copias de seguridad» (no es una prueba normal).
// Se generan con: flutter test tool/capturas --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/copias.dart';
import 'package:kipu/screens/ayuda.dart';
import 'package:kipu/screens/copias.dart';
import 'package:kipu/screens/shell.dart' show seccionShell;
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

Future<void> _tam(WidgetTester t, Size s, double dpr) async {
  t.view.physicalSize = s * dpr;
  t.view.devicePixelRatio = dpr;
  addTearDown(t.view.reset);
  debugDisableShadows = false;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_PE');
    await _fuentes();
    debugDisableShadows = true;
  });

  final ahora = DateTime.now();

  testWidgets('celular sin copias', (t) async {
    await _tam(t, const Size(412, 1000), 2);
    copias.estado.value = const EstadoCopias();
    copias.ajustes.value = const AjustesCopias();
    await t.pumpWidget(_app(PantallaCopias()));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('1-celular-sin-copias.png'));
    debugDisableShadows = true;
  });

  testWidgets('celular con copia', (t) async {
    await _tam(t, const Size(412, 1000), 2);
    copias.estado.value = EstadoCopias(ultima: ahora.subtract(const Duration(minutes: 12)));
    copias.ajustes.value = const AjustesCopias(frecuencia: Frecuencia.diaria, conservar: 10);
    await t.pumpWidget(_app(PantallaCopias()));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('2-celular-con-copia.png'));
    debugDisableShadows = true;
  });

  testWidgets('ajustes de las copias', (t) async {
    await _tam(t, const Size(412, 1000), 2);
    copias.estado.value = EstadoCopias(ultima: ahora.subtract(const Duration(hours: 3)));
    copias.ajustes.value = const AjustesCopias();
    await t.pumpWidget(_app(PantallaCopias()));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Ajustes de las copias'));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('3-ajustes.png'));
    debugDisableShadows = true;
  });

  testWidgets('computadora', (t) async {
    await _tam(t, const Size(1280, 900), 1.5);
    copias.estado.value = EstadoCopias(ultima: ahora.subtract(const Duration(days: 1, hours: 2)));
    copias.ajustes.value = const AjustesCopias();
    await t.pumpWidget(_app(PantallaCopias()));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('4-computadora.png'));
    debugDisableShadows = true;
  });

  // Como la ve la docente en la web: sin carpeta y con Drive disponible.
  for (final (nombre, tam, dpr) in [
    ('pc', const Size(1280, 820), 2.0),
    ('celular', const Size(390, 900), 2.0),
  ]) {
    testWidgets('web sin Drive $nombre', (t) async {
      await _tam(t, tam, dpr);
      copias.estado.value = const EstadoCopias();
      copias.ajustes.value = const AjustesCopias();
      await t.pumpWidget(
        _app(PantallaCopias(carpetaLocal: false, conDrive: true)),
      );
      await t.pumpAndSettle();
      // Sin dónde guardar sola, no ofrece la copia automática.
      expect(find.text('Copia automática'), findsNothing);
      expect(find.byTooltip('Ajustes de las copias'), findsNothing);
      expect(find.text('Descargar copia'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('sincronizar-web-$nombre.png'),
      );
      debugDisableShadows = true;
    });

    testWidgets('web con Drive $nombre', (t) async {
      await _tam(t, tam, dpr);
      final hace = ahora.subtract(const Duration(minutes: 12));
      copias.estado.value = EstadoCopias(
        ultima: hace,
        ultimaDrive: hace,
        cuentaDrive: 'lucia.ramos@gmail.com',
      );
      copias.ajustes.value = const AjustesCopias();
      await t.pumpWidget(
        _app(PantallaCopias(carpetaLocal: false, conDrive: true)),
      );
      await t.pumpAndSettle();
      expect(find.text('Copia automática'), findsOneWidget);
      expect(find.text('Desconectar'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('sincronizar-drive-$nombre.png'),
      );
      debugDisableShadows = true;
    });

    testWidgets('ayuda $nombre', (t) async {
      await _tam(t, tam, dpr);
      await t.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => mostrarAyuda(c),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('abrir'));
      await t.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('ayuda-$nombre.png'),
      );
      // Tocar un tema cierra la ayuda y abre su sección.
      seccionShell.value = 0;
      await t.ensureVisible(find.text('Arma tu horario'));
      await t.pumpAndSettle();
      await t.tap(find.text('Arma tu horario'));
      await t.pumpAndSettle();
      expect(find.text('Ayuda'), findsNothing);
      expect(seccionShell.value, isNot(0));
      debugDisableShadows = true;
    });
  }
}
