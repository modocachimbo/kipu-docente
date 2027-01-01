// Capturas del dictado por voz en la conclusión, el salón y el anecdotario.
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
import 'package:kipu/data/diario_db.dart';
import 'package:kipu/data/registro.dart';
import 'package:kipu/data/voz/motor_voz.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/diario_estudiantes.dart';
import 'package:kipu/screens/registro.dart';
import 'package:kipu/theme.dart';
import 'package:kipu/widgets/dictado.dart';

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

class _Voz implements MotorVoz {
  late void Function(String) oir;
  late void Function(FallaVoz?) fin;

  @override
  Future<void> escuchar({
    required void Function(String texto) alOir,
    required void Function(FallaVoz? falla) alTerminar,
  }) async {
    oir = alOir;
    fin = alTerminar;
  }

  @override
  void parar() => fin(null);
  @override
  void cancelar() {}
}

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

  late _Voz voz;

  Future<void> esperar(WidgetTester t, [int veces = 8]) async {
    for (var i = 0; i < veces; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<CursoConColegio> preparar(WidgetTester t, Size tam, double dpr) async {
    debugDisableShadows = false;
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    motorVoz = voz = _Voz();
    late CursoConColegio c;
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      c = (await app.db.verCursos().first).firstWhere(
        (c) => c.colegio.nombre == 'I.E. Nikola Tesla',
      );
      await app.db.guardarPeriodoRegistro(c.curso.id, 1);
    });
    return c;
  }

  Future<void> foto(WidgetTester t, String nombre) async {
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('dictado-$nombre.png'),
    );
    debugDisableShadows = false;
  }

  Future<void> cerrar(WidgetTester t) async {
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  }

  for (final (n, tam, dpr) in [
    ('pc', const Size(1440, 900), 1.5),
    ('celular', const Size(390, 844), 2.0),
    ('angosto', const Size(320, 640), 1.0),
  ]) {
    testWidgets('conclusión $n', (t) async {
      final c = await preparar(t, tam, dpr);
      await t.pumpWidget(_app(RegistroCurso(datos: c)));
      await esperar(t, 20);
      await t.ensureVisible(find.textContaining('C2').first);
      await esperar(t, 2);
      await t.tap(find.textContaining('C2').first);
      await esperar(t, 4);
      if (n != 'pc') {
        await t.drag(find.text('F2'), const Offset(-400, 0));
        await esperar(t, 4);
      }
      await t.tap(find.textContaining('Reconoce las ideas').first);
      await esperar(t, 4);
      final campo = t
          .widget<TextField>(find.byKey(const Key('conclusion')))
          .controller!;
      campo.clear();
      await t.ensureVisible(find.text('Dictar'));
      await esperar(t, 2);
      await t.tap(find.text('Dictar'));
      await esperar(t, 5);
      expect(find.text('Dictar con tu voz'), findsOneWidget);
      await foto(t, 'permiso-$n');
      await t.tap(find.text('Empezar'));
      await esperar(t, 6);
      voz.oir(
        'explica los cambios de la materia con ejemplos de su casa punto '
        'le falta usar los términos científicos coma por eso',
      );
      await esperar(t, 3);
      await foto(t, 'conclusion-$n');
      // Al pasar a otro estudiante, el dictado no lo sigue.
      final dictado = campo.text;
      await t.ensureVisible(find.text('Siguiente'));
      await t.tap(find.text('Siguiente'));
      await esperar(t, 4);
      final otro = campo.text;
      expect(otro, isNot(dictado));
      voz.oir('esto ya no va');
      await esperar(t, 2);
      expect(campo.text, otro);
      expect(find.text('Terminar'), findsNothing);
      await t.tap(find.text('Anterior'));
      await esperar(t, 4);
      expect(campo.text, dictado);
      await cerrar(t);
    });

    testWidgets('anécdota $n', (t) async {
      final c = await preparar(t, tam, dpr);
      late Estudiante e;
      await t.runAsync(
        () async => e = (await app.db.verEstudiantes(c.curso.id).first).first,
      );
      await t.runAsync(() => app.db.guardarAjuste(claveAvisoDictado, '1'));
      await t.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (x) => TextButton(
                onPressed: () =>
                    editarAnecdota(x, cursoId: c.curso.id, estudiante: e),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('abrir'));
      await esperar(t);
      await t.ensureVisible(find.text('Dictar'));
      await esperar(t, 2);
      await foto(t, 'anecdota-antes-$n');
      await t.tap(find.text('Dictar'));
      await esperar(t, 5);
      voz.oir(
        'durante el recreo ayudó a un compañero que se cayó coma lo acompañó '
        'a la enfermería y avisó al auxiliar punto',
      );
      await esperar(t, 3);
      await foto(t, 'anecdota-$n');
      await t.tap(find.text('Terminar'));
      await esperar(t, 2);
      await t.ensureVisible(find.text('Guardar'));
      await t.tap(find.text('Guardar'));
      await esperar(t, 6);
      final l = await t.runAsync(
        () => app.db.verAnecdotas(cursoId: c.curso.id).first,
      );
      expect(
        l!.map((x) => x.$1.texto),
        contains(endsWith('avisó al auxiliar.')),
      );
      await cerrar(t);
    });

    testWidgets('salón $n', (t) async {
      final c = await preparar(t, tam, dpr);
      await t.runAsync(() => app.db.guardarAjuste(claveAvisoDictado, '1'));
      await t.pumpWidget(_app(RegistroCurso(datos: c)));
      await esperar(t, 20);
      await t.ensureVisible(find.textContaining('C2').first);
      await esperar(t, 2);
      await t.tap(find.textContaining('C2').first);
      await esperar(t, 4);
      final llenar = find.byTooltip('Llenar para todo el salón');
      await t.ensureVisible(llenar);
      await esperar(t, 3);
      await t.tap(llenar);
      await esperar(t);
      await t.tap(find.byTooltip('Dictar').first);
      await esperar(t, 5);
      voz.oir('participa más en los experimentos');
      await esperar(t, 3);
      expect(find.byTooltip('Terminar de dictar'), findsOneWidget);
      await foto(t, 'salon-$n');
      await cerrar(t);
    });
  }
}
