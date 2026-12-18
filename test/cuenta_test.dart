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

  test('entrar con Google crea la cuenta y respeta la de otro correo', () async {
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
      await db.entrarConProveedor(proveedor: 'google', correo: 'otro@gmail.com'),
      isNotNull,
    );
    await db.close();
  });

  test('entrar con Google conserva la contraseña del mismo correo', () async {
    final db = KipuDb(NativeDatabase.memory());
    await db.crearCuentaCorreo(correo: 'ana@gmail.com', clave: 'secreta1');
    await db.cerrarSesion();
    await db.entrarConProveedor(proveedor: 'google', correo: 'ana@gmail.com');
    await db.cerrarSesion();
    expect(await db.iniciarSesionCorreo('ana@gmail.com', 'secreta1'), isNull);
    await db.close();
  });
}
