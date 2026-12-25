// Capturas y pruebas de la columna calculada y de la descarga del Registro.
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
import 'package:kipu/data/registro.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/registro.dart';
import 'package:kipu/theme.dart';

Future<void> _fuentes() async {
  final f = FontLoader('Outfit');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
  }
  await f.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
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

  late CursoConColegio curso;

  Future<void> abrirElite(
    WidgetTester t,
    Size tam,
    double dpr, {
    int? periodo,
  }) async {
    debugDisableShadows = false; // sombras reales en las capturas
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      final cursos = await app.db.verCursos().first;
      curso = cursos.firstWhere((c) => c.colegio.nombre == 'Elite School');
      if (periodo != null) {
        await app.db.guardarPeriodoRegistro(curso.curso.id, periodo);
      }
    });
    await t.pumpWidget(_app(RegistroCurso(datos: curso)));
    await esperar(t);
  }

  Future<void> cerrar(WidgetTester t) async {
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> foto(WidgetTester t, String nombre) async {
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$nombre.png'),
    );
  }

  const pc = Size(1366, 768);
  const cel = Size(412, 915);

  /// Espera a que aparezca (los cálculos tardan más en las pruebas).
  Future<void> hasta(WidgetTester t, Finder f) async {
    for (var i = 0; i < 40 && f.evaluate().isEmpty; i++) {
      await esperar(t, 5);
    }
    await esperar(t, 5);
  }

  Future<void> tocar(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await esperar(t, 5);
  }

  for (final (donde, tam, dpr) in [('pc', pc, 1.5), ('celular', cel, 2.0)]) {
    testWidgets('$donde: columna calculada', (t) async {
      await abrirElite(t, tam, dpr, periodo: 4);
      await tocar(t, find.text('Prom.'));
      await tocar(t, find.text('Editar columna'));
      await t.ensureVisible(find.text('¿Qué columnas entran?'));
      await esperar(t, 3);
      while (find.text('Calculando…').evaluate().isNotEmpty) {
        await esperar(t, 5);
      }
      await foto(t, 'calculada-$donde-promedio');

      // Pesos por grupo: sugerir otra vez cambia los campos.
      final pesos = find.descendant(
        of: find
            .ancestor(
              of: find.text('Pesos por grupo'),
              matching: find.byType(Row),
            )
            .first,
        matching: find.byType(Switch),
      );
      if (find.text('Agregar grupo').evaluate().isEmpty) await tocar(t, pesos);
      final campo = find.byType(TextFormField).first;
      await t.enterText(campo, 'Cambiado');
      await esperar(t, 2);
      await tocar(t, find.text('Sugerir según los códigos'));
      expect(find.text('Cambiado'), findsNothing);
      await foto(t, 'calculada-$donde-grupos');

      await tocar(t, find.text('Elegir'));
      await foto(t, 'calculada-$donde-elegir');
      await tocar(t, find.text('Cancelar').last);

      await tocar(t, find.text('Fórmula'));
      await tocar(t, find.widgetWithText(ActionChip, 'F1'));
      await tocar(t, find.text('×'));
      await tocar(t, find.text(','));
      await tocar(t, find.text('4').last);
      expect(find.text('F1 × 0,4'), findsWidgets);
      await foto(t, 'calculada-$donde-formula');
      await cerrar(t);
    });

    testWidgets('$donde: cómo salió la nota', (t) async {
      await abrirElite(t, tam, dpr, periodo: 4);
      await tocar(t, find.textContaining('13,8').first);
      await hasta(t, find.text('Entendido'));
      await foto(t, 'calculada-$donde-detalle');
      await tocar(t, find.text('Entendido'));
      expect(find.text('Entendido'), findsNothing);
      await cerrar(t);
    });

    testWidgets('$donde: descargar', (t) async {
      await abrirElite(t, tam, dpr, periodo: 4);
      await tocar(
        t,
        donde == 'pc' ? find.text('Descargar') : find.byTooltip('Descargar registro'),
      );
      await hasta(t, find.text('Todo el año'));
      await foto(t, 'descargar-$donde');
      await tocar(t, find.text('Todo el año'));
      expect(find.textContaining('4 periodos'), findsOneWidget);
      await cerrar(t);
    });
  }
}
