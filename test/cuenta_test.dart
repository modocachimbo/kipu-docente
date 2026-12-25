import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kipu/data/cuenta.dart';
import 'package:kipu/data/database.dart';

void main() {
  test('la prueba dura 7 días y luego vence', () {
    final p = Plan('prueba', DateTime(2026, 11, 11, 17, 30));
    expect(p.diasRestantes(DateTime(2026, 11, 11)), 7);
    expect(p.diasRestantes(DateTime(2026, 11, 16)), 2);
    expect(p.vencido(DateTime(2026, 11, 17)), false);
    expect(p.vencido(DateTime(2026, 11, 18)), true);
  });

  test('el plan se guarda y se lee', () {
    final p = Plan('anual', DateTime(2026, 3, 1));
    final q = Plan.deTexto(p.aTexto())!;
    expect(q.tipo, 'anual');
    expect(q.diasTotales, 365);
    expect(Plan.deTexto('basura'), isNull);
  });

  test('correo válido', () {
    expect(correoValido('lucia@gmail.com'), true);
    expect(correoValido('lucia@'), false);
    expect(normalizarCorreo(' Lucia@Gmail.COM '), 'lucia@gmail.com');
  });

  test(
    'entrar con Google crea la cuenta y respeta la de otro correo',
    () async {
      final db = KipuDb(NativeDatabase.memory());
      expect(
        await db.entrarConProveedor(
          proveedor: 'google',
          correo: 'Lucia@Gmail.com',
          nombre: 'Lucía Pérez',
        ),
        isNull,
      );
      final c = (await db.leerCuenta())!;
      expect(c.proveedor, 'google');
      expect(c.correo, 'lucia@gmail.com');
      expect(c.nombre, 'Lucía Pérez');
      expect(await db.verSesion().first, isTrue);
      // Otro correo en el mismo equipo no reemplaza la cuenta.
      expect(
        await db.entrarConProveedor(
          proveedor: 'google',
          correo: 'otro@gmail.com',
        ),
        isNotNull,
      );
      await db.close();
    },
  );

  test('entrar con Google conserva la contraseña del mismo correo', () async {
    final db = KipuDb(NativeDatabase.memory());
    await db.crearCuentaCorreo(correo: 'ana@gmail.com', clave: 'secreta1');
    await db.cerrarSesion();
    await db.entrarConProveedor(proveedor: 'google', correo: 'ana@gmail.com');
    await db.cerrarSesion();
    expect(await db.iniciarSesionCorreo('ana@gmail.com', 'secreta1'), isNull);
    await db.close();
  });

  test('crear la cuenta otra vez no cambia la contraseña', () async {
    final db = KipuDb(NativeDatabase.memory());
    await db.crearCuentaCorreo(correo: 'ana@gmail.com', clave: 'secreta1');
    await db.cerrarSesion();
    expect(
      await db.crearCuentaCorreo(correo: 'Ana@gmail.com', clave: 'intruso1'),
      contains('Ya tienes una cuenta'),
    );
    expect(await db.verSesion().first, isFalse);
    expect(
      await db.iniciarSesionCorreo('ana@gmail.com', 'intruso1'),
      isNotNull,
    );
    expect(await db.iniciarSesionCorreo('ana@gmail.com', 'secreta1'), isNull);
    await db.close();
  });

  test('una cuenta de Google no se toma creando una contraseña', () async {
    final db = KipuDb(NativeDatabase.memory());
    await db.entrarConProveedor(proveedor: 'google', correo: 'ana@gmail.com');
    await db.cerrarSesion();
    expect(
      await db.crearCuentaCorreo(correo: 'ana@gmail.com', clave: 'intruso1'),
      contains('Google'),
    );
    expect(await db.verSesion().first, isFalse);
    await db.close();
  });

  test('la pregunta recupera la contraseña y limita los intentos', () async {
    final db = KipuDb(NativeDatabase.memory());
    await db.crearCuentaCorreo(correo: 'ana@gmail.com', clave: 'secreta1');
    expect(
      await db.recuperarClave(respuesta: 'x', nueva: 'nueva123'),
      contains('no tiene pregunta'),
    );
    await db.guardarPregunta(preguntasClave.first, 'Peluchín');
    expect((await db.leerCuenta())!.respuesta, isNot(contains('eluch')));
    await db.cerrarSesion();
    final t = DateTime(2026, 12, 25, 10);
    for (var i = 0; i < 5; i++) {
      expect(
        await db.recuperarClave(respuesta: 'no', nueva: 'nueva123', ahora: t),
        contains('no es correcta'),
      );
    }
    // Con cinco fallos ni la respuesta buena sirve hasta que pase el tiempo.
    expect(
      await db.recuperarClave(
        respuesta: 'Peluchín',
        nueva: 'nueva123',
        ahora: t.add(const Duration(minutes: 5)),
      ),
      contains('10 minutos'),
    );
    expect(await db.verSesion().first, isFalse);
    expect(
      await db.recuperarClave(
        respuesta: ' PELUCHIN ',
        nueva: 'nueva123',
        ahora: t.add(const Duration(minutes: 15)),
      ),
      isNull,
    );
    expect(await db.verSesion().first, isTrue);
    expect(
      await db.iniciarSesionCorreo('ana@gmail.com', 'secreta1'),
      isNotNull,
    );
    expect(await db.iniciarSesionCorreo('ana@gmail.com', 'nueva123'), isNull);
    await db.close();
  });

  test('cambiar la contraseña pide la actual', () async {
    final db = KipuDb(NativeDatabase.memory());
    await db.crearCuentaCorreo(correo: 'ana@gmail.com', clave: 'secreta1');
    expect(await db.cambiarClave(actual: 'mal', nueva: 'nueva123'), isNotNull);
    expect(
      await db.cambiarClave(actual: 'secreta1', nueva: 'nueva123'),
      isNull,
    );
    expect(await db.iniciarSesionCorreo('ana@gmail.com', 'nueva123'), isNull);
    await db.close();
  });

  test('después de la cuenta de prueba se puede crear la propia', () async {
    final db = KipuDb(NativeDatabase.memory());
    await db.entrarConCuentaDePrueba(() async {});
    await db.cerrarSesion();
    expect(
      await db.crearCuentaCorreo(correo: 'ana@gmail.com', clave: 'secreta1'),
      isNull,
    );
    expect((await db.leerCuenta())!.correo, 'ana@gmail.com');
    expect(await db.leerAjuste('nombre'), isNull);
    await db.close();
  });
}
