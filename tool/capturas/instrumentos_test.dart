// Capturas del editor de instrumentos y de la pantalla para evaluar.
// Se generan con: flutter test tool/capturas --update-goldens
import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull, Column;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/evaluacion_db.dart';
import 'package:kipu/data/instrumentos.dart';
import 'package:kipu/data/instrumentos_ejemplos.dart';
import 'package:kipu/data/paises.dart';
import 'package:kipu/data/registro.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/instrumento_editor.dart';
import 'package:kipu/theme.dart';

Future<void> _fuentes() async {
  final f = FontLoader('Outfit');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
  }
  await f.load();
  final m = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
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

  Instrumento ejemplo(String id) =>
      ejemplosInstrumentos.firstWhere((e) => e.id == id);

  void pantalla(WidgetTester t, Size tam) {
    debugDisableShadows = false; // sombras reales en las capturas
    t.view.physicalSize = tam * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  Future<void> cerrar(WidgetTester t) async {
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> foto(WidgetTester t, String nombre) =>
      expectLater(find.byType(MaterialApp), matchesGoldenFile('$nombre.png'));

  const pc = Size(1366, 1000);
  const celular = Size(390, 1500);

  final examen = Instrumento(
    id: 'x',
    tipo: TipoInstrumento.prueba,
    nombre: 'Examen de la célula',
    items: const [
      ItemInstrumento(
        id: 'a',
        texto: '¿Qué parte controla la célula?',
        peso: 2,
        opciones: 4,
        clave: 1,
      ),
      ItemInstrumento(
        id: 'b',
        texto: 'La célula vegetal tiene pared celular',
        peso: 2,
        opciones: 2,
        clave: 0,
      ),
      ItemInstrumento(id: 'c', texto: 'Explica la fotosíntesis', peso: 2),
    ],
  );

  for (final (nombre, tam) in [('pc', pc), ('celular', celular)]) {
    testWidgets('editor de rúbrica en $nombre', (t) async {
      pantalla(t, tam);
      await t.pumpWidget(
        _app(EditorInstrumento(inicial: ejemplo('ej-exposicion'))),
      );
      await t.pumpAndSettle();
      await foto(t, 'editor-rubrica-$nombre');
      await cerrar(t);
    });

    testWidgets('editor de lista y de examen en $nombre', (t) async {
      pantalla(t, tam);
      await t.pumpWidget(
        _app(EditorInstrumento(inicial: ejemplo('ej-exposicion-cotejo'))),
      );
      await t.pumpAndSettle();
      await foto(t, 'editor-lista-$nombre');
      await t.pumpWidget(
        _app(EditorInstrumento(key: UniqueKey(), inicial: examen)),
      );
      await t.pumpAndSettle();
      await foto(t, 'editor-examen-$nombre');
      await cerrar(t);
    });
  }

  testWidgets('quitar un criterio se puede deshacer', (t) async {
    pantalla(t, celular);
    final ins = ejemplo('ej-exposicion');
    await t.pumpWidget(_app(EditorInstrumento(inicial: ins)));
    await t.pumpAndSettle();
    final primero = find.widgetWithText(TextFormField, ins.items.first.texto);
    expect(primero, findsOneWidget);
    await t.tap(find.byTooltip('Opciones del criterio').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Quitar'));
    await t.pumpAndSettle();
    expect(primero, findsNothing);
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(primero, findsOneWidget);
    await cerrar(t);
  });

  testWidgets('guardar incompleto sube y muestra lo que falta', (t) async {
    pantalla(t, const Size(390, 700));
    await t.pumpWidget(
      _app(
        EditorInstrumento(
          nuevo: true,
          inicial: ejemplo('ej-exposicion').copiar(nombre: ''),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(find.textContaining('Escribe un nombre').hitTestable(), findsOne);
    await cerrar(t);
  });

  Future<(RegistroColumna, List<Estudiante>)> abrirEvaluar(
    WidgetTester t,
    Size tam,
  ) async {
    pantalla(t, tam);
    late RegistroColumna col;
    late List<Estudiante> est;
    late Escala escala;
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      final c = (await app.db.verCursos().first).firstWhere(
        (c) => c.colegio.nombre == 'Elite School',
      );
      final p = await app.db.periodoRegistro(c.curso.id);
      col = (await app.db.verColumnas(c.curso.id, p).first).first;
      est = await app.db.verEstudiantes(c.curso.id).first;
      await app.db.guardarMarcas(col.id, est.map((e) => e.id), null);
      for (final e in est) {
        await app.db.ponerNota(col.id, e.id, '15');
      }
      escala = paises.expand((p) => p.escalas).firstWhere((e) => e.numerica);
    });
    await t.pumpWidget(
      _app(
        Builder(
          builder: (c) => TextButton(
            onPressed: () => evaluarConInstrumento(
              c,
              columna: col,
              instrumento: ejemplo('ej-exposicion'),
              escala: escala,
              estudiantes: est,
              inicio: 1,
              equipos: const {},
              color: const Color(0xFF8B5CF6),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await esperar(t, 8);
    return (col, est);
  }

  for (final (nombre, tam) in [('pc', pc), ('celular', celular)]) {
    testWidgets('evaluar con rúbrica en $nombre', (t) async {
      final (col, est) = await abrirEvaluar(t, tam);
      Future<String?> nota(int i) async =>
          (await t.runAsync<String?>(() => _nota(col.id, est[i].id)));

      // Sin marcar nada, avanzar no borra la nota puesta a mano.
      await t.tap(find.text('Siguiente'));
      await esperar(t, 6);
      expect(find.textContaining('3 de '), findsOneWidget);
      expect(await nota(1), '15');

      await t.tap(find.textContaining('Marcar lo que falta'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Guardar y seguir'), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
      await foto(t, 'evaluar-rubrica-$nombre');

      // «Anterior» guarda lo marcado antes de cambiar de estudiante.
      await t.tap(find.byTooltip('Anterior'));
      await esperar(t, 8);
      expect(find.textContaining('2 de '), findsOneWidget);
      expect(await nota(2), '20');

      // Al salir con algo sin guardar, pregunta.
      await t.tap(find.textContaining('Marcar lo que falta'));
      await t.pump(const Duration(milliseconds: 400));
      unawaited(t.state<NavigatorState>(find.byType(Navigator)).maybePop());
      await esperar(t, 6);
      await t.tap(find.text('Guardar y salir'));
      await esperar(t, 10);
      expect(find.text('abrir'), findsOneWidget);
      expect(await nota(1), '20');
      await cerrar(t);
    });
  }
}

Future<String?> _nota(int columna, int estudiante) async =>
    (await (app.db.select(app.db.registroNotas)..where(
              (n) =>
                  n.columnaId.equals(columna) &
                  n.estudianteId.equals(estudiante),
            ))
            .getSingleOrNull())
        ?.valor;
