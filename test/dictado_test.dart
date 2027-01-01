import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/dictado.dart';
import 'package:kipu/data/voz/motor_voz.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/widgets/dictado.dart';

class _Voz implements MotorVoz {
  void Function(String)? oir;
  void Function(FallaVoz?)? fin;
  int ratos = 0, cancelados = 0;
  bool parado = false;

  @override
  Future<void> escuchar({
    required void Function(String texto) alOir,
    required void Function(FallaVoz? falla) alTerminar,
  }) async {
    ratos++;
    parado = false;
    oir = alOir;
    fin = alTerminar;
  }

  @override
  void parar() => parado = true;

  @override
  void cancelar() {
    cancelados++;
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('signos', () {
    for (final (dicho, sale) in [
      (
        'resuelve problemas coma pero le falta explicar punto debe practicar',
        'Resuelve problemas, pero le falta explicar. Debe practicar',
      ),
      (
        'llegó tarde punto aparte se avisó a su mamá',
        'Llegó tarde.\nSe avisó a su mamá',
      ),
      ('lee bien punto y coma escribe poco', 'Lee bien; escribe poco'),
      ('le faltó un punto para aprobar', 'Le faltó un punto para aprobar'),
      ('explica su punto de vista', 'Explica su punto de vista'),
      ('sacó 15 punto debe seguir así', 'Sacó 15. Debe seguir así'),
      ('sacó 15 punto 5', 'Sacó 15 punto 5'),
      ('subió 1 punto en la prueba', 'Subió 1 punto en la prueba'),
      ('se pidió que coma su lonchera', 'Se pidió que coma su lonchera'),
      ('ya trae el signo. punto sigue', 'Ya trae el signo. Sigue'),
      ('trabajó en equipo punto', 'Trabajó en equipo.'),
      ('ñaña punto élida ayudó', 'Ñaña. Élida ayudó'),
      ('', ''),
    ]) {
      test('«$dicho»', () => expect(ponerSignos(dicho), sale));
    }
  });

  test('entra donde está el cursor', () {
    expect(
      unirDictado('Ana participa', 'y ayuda', '').$1,
      'Ana participa y ayuda',
    );
    expect(
      unirDictado('Ana participa.', 'ayuda', '').$1,
      'Ana participa. Ayuda',
    );
    expect(unirDictado('Ana ', 'participa', 'mucho').$1, 'Ana participa mucho');
    expect(unirDictado('Ana', 'coma', '. Fin').$1, 'Ana coma. Fin');
    expect(unirDictado('Ana', ' ', ' va'), ('Ana va', 3));
  });

  group('botón', () {
    late _Voz voz;
    late TextEditingController a, b;

    Future<void> abrir(WidgetTester t, {bool avisado = true, int? max}) async {
      voz = _Voz();
      motorVoz = voz;
      a = TextEditingController();
      b = TextEditingController();
      await t.runAsync(() async {
        app.db = KipuDb(NativeDatabase.memory());
        if (avisado) await app.db.guardarAjuste(claveAvisoDictado, '1');
      });
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TextField(controller: a),
                Dictado(campo: a, color: Colors.blue, maximo: max),
                TextField(controller: b),
                Dictado(campo: b, color: Colors.blue, compacto: true),
              ],
            ),
          ),
        ),
      );
    }

    Future<void> tocar(WidgetTester t, Finder f) async {
      await t.tap(f);
      for (var i = 0; i < 5; i++) {
        await t.runAsync(
          () => Future.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    Future<void> cerrar(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    }

    testWidgets('sigue entre pausas y termina al tocar', (t) async {
      await abrir(t);
      await tocar(t, find.text('Dictar'));
      expect(find.text('Terminar'), findsOneWidget);
      voz.oir!('participa');
      voz.oir!('participa en clase');
      voz.fin!(null);
      await t.pump(const Duration(milliseconds: 300));
      expect(voz.ratos, 2);
      voz.oir!('coma ayuda');
      expect(a.text, 'Participa en clase, ayuda');
      await t.tap(find.text('Terminar'));
      expect(voz.parado, isTrue);
      // El último texto todavía llega.
      voz.oir!('coma ayuda a todos');
      voz.fin!(null);
      await t.pump();
      expect(a.text, 'Participa en clase, ayuda a todos');
      expect(find.text('Dictar'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      expect(voz.ratos, 2);
      await cerrar(t);
    });

    testWidgets('si nadie habla se apaga y avisa', (t) async {
      await abrir(t);
      await tocar(t, find.text('Dictar'));
      voz.fin!(null);
      await t.pump(const Duration(milliseconds: 300));
      voz.fin!(null);
      await t.pump();
      expect(find.textContaining('No te escuché'), findsOneWidget);
      await cerrar(t);
    });

    testWidgets('escribir a mano lo detiene sin perder nada', (t) async {
      await abrir(t);
      await tocar(t, find.text('Dictar'));
      final oir = voz.oir!;
      oir('hola');
      a.text = 'Hola a mano';
      await t.pump();
      expect(find.text('Dictar'), findsOneWidget);
      oir('hola tarde');
      expect(a.text, 'Hola a mano');
      await cerrar(t);
    });

    testWidgets('dictar en otro cuadro apaga el primero', (t) async {
      await abrir(t);
      await tocar(t, find.text('Dictar'));
      final viejo = voz.oir!;
      await tocar(t, find.byTooltip('Dictar'));
      viejo('tarde');
      voz.oir!('nuevo');
      expect(a.text, '');
      expect(b.text, 'Nuevo');
      expect(find.text('Dictar'), findsOneWidget);
      await cerrar(t);
      expect(voz.cancelados, 2);
    });

    testWidgets('no pasa del máximo', (t) async {
      await abrir(t, max: 10);
      await tocar(t, find.text('Dictar'));
      voz.oir!('una frase muy larga');
      await t.pump();
      expect(a.text, 'Una frase ');
      expect(find.textContaining('máximo de 10'), findsOneWidget);
      await cerrar(t);
    });

    testWidgets('sin permiso lo explica, también en compacto', (t) async {
      await abrir(t);
      await tocar(t, find.byTooltip('Dictar'));
      voz.fin!(FallaVoz.permiso);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('no tiene permiso'), findsOneWidget);
      await tocar(t, find.text('Entendido'));
      await cerrar(t);
    });

    testWidgets('la primera vez explica el micrófono', (t) async {
      await abrir(t, avisado: false);
      await tocar(t, find.text('Dictar'));
      await tocar(t, find.text('Ahora no'));
      await t.pump(const Duration(milliseconds: 400));
      expect(voz.ratos, 0);
      await tocar(t, find.text('Dictar'));
      await tocar(t, find.text('Empezar'));
      expect(voz.ratos, 1);
      await cerrar(t);
    });
  });
}
