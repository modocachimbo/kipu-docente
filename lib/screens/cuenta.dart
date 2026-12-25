import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/copias.dart';
import '../data/cuenta.dart';
import '../data/legal.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/elegir_cumple.dart' show textoCumple;
import '../widgets/firma.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/ventana.dart';
import 'bienvenida.dart' show EditarPerfil;
import 'clave.dart';
import 'cursos.dart' show confirmar;
import 'shell.dart' show irASeccion;

const _rojo = Color(0xFFD0384E);

// ------------------------------------------------------------- Foto docente

/// Cara del personaje del docente, recortada en un círculo con un aro de
/// color (el mismo de la foto del encabezado de Inicio).
class FotoDocente extends StatelessWidget {
  final double tamano;
  const FotoDocente({super.key, this.tamano = 52});

  @override
  Widget build(BuildContext context) {
    final aro = tamano >= 70 ? 3.5 : 2.5;
    return StreamBuilder<String?>(
      stream: db.verAjuste('genero'),
      builder: (context, genero) => Container(
        width: tamano,
        height: tamano,
        padding: EdgeInsets.all(aro),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(
            colors: [
              KipuColores.morado,
              const Color(0xFF8B5CF6),
              const Color(0xFFFF3B7F),
              const Color(0xFFFF9500),
              KipuColores.morado,
            ],
          ),
        ),
        child: Container(
          padding: EdgeInsets.all(aro * .8),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: KipuColores.moradoClaro,
            ),
            clipBehavior: Clip.antiAlias,
            child: Transform.scale(
              scale: 2.6,
              alignment: const Alignment(0, -0.82),
              child: Image.asset(
                genero.data == 'profesora'
                    ? 'assets/img/profesora.png'
                    : 'assets/img/profesor.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------- Menú de la foto docente

/// Menú que se abre al tocar la foto del Dashboard: en PC sale arriba a la
/// derecha y en el celular sube desde abajo.
Future<void> abrirMenuCuenta(BuildContext context) {
  final pantalla = MediaQuery.sizeOf(context);
  if (pantalla.width >= 700) {
    // El menú sale justo debajo de la foto que se tocó.
    final caja = context.findRenderObject() as RenderBox?;
    final pos = caja?.localToGlobal(Offset.zero) ?? Offset.zero;
    final derecha = caja == null
        ? 24.0
        : (pantalla.width - pos.dx - caja.size.width).clamp(8.0, 2000.0);
    final arriba = caja == null ? 90.0 : pos.dy + caja.size.height + 8;
    return showDialog(
      context: context,
      barrierColor: Colors.black12,
      builder: (ctx) => Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: EdgeInsets.only(top: arriba, right: derecha),
          child: Material(
            color: Colors.white,
            elevation: 12,
            shadowColor: KipuColores.tinta.withValues(alpha: .25),
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              width: 320,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: _MenuCuenta(cerrar: () => Navigator.pop(ctx)),
              ),
            ),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: _MenuCuenta(cerrar: () => Navigator.pop(ctx)),
      ),
    ),
  );
}

class _MenuCuenta extends StatelessWidget {
  final VoidCallback cerrar;
  const _MenuCuenta({required this.cerrar});

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    void abrir(Widget w) {
      cerrar();
      nav.push(MaterialPageRoute(builder: (_) => w));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 4, 8, 10),
          child: _Quien(),
        ),
        const Divider(height: 1),
        const SizedBox(height: 6),
        _ItemMenu(
          icono: KipuIcono.estudiantes,
          tono: const Color(0xFF2F7BFF),
          texto: 'Mi perfil',
          onTap: () => abrir(const MiCuenta()),
        ),
        if (cobrosActivos)
          _ItemMenu(
            icono: KipuIcono.estrella,
            tono: const Color(0xFFF5B400),
            texto: 'Mi plan',
            extra: const _PildoraPlan(),
            onTap: () => abrir(const PantallaPlanes()),
          ),
        _ItemMenu(
          icono: KipuIcono.engranaje,
          tono: colorSeccion('General'),
          texto: 'Configuración',
          onTap: () {
            cerrar();
            nav.popUntil((r) => r.isFirst);
            irASeccion('General');
          },
        ),
        _ItemMenu(
          icono: KipuIcono.candado,
          tono: const Color(0xFF00BFA5),
          texto: 'Términos y privacidad',
          onTap: () => abrir(const PantallaLegal(politicaPrivacidad)),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          child: Divider(height: 1),
        ),
        _ItemMenu(
          icono: KipuIcono.salir,
          tono: const Color(0xFFFF3B4E),
          texto: 'Cerrar sesión',
          color: _rojo,
          onTap: () async {
            cerrar();
            await pedirCerrarSesion(context);
          },
        ),
      ],
    );
  }
}

/// Contraseña y pregunta de recuperación. La cuenta de prueba no las tiene.
class _Seguridad extends StatelessWidget {
  const _Seguridad();

  @override
  Widget build(BuildContext context) => StreamBuilder<Cuenta?>(
    stream: db.verCuenta(),
    builder: (context, s) {
      final c = s.data;
      if (c == null || c.proveedor == 'demo') return const SizedBox.shrink();
      return _Grupo([
        _Fila(
          c.tieneClave ? 'Cambiar contraseña' : 'Poner una contraseña',
          icono: KipuIcono.llave,
          tono: const Color(0xFFFF9500),
          sub: c.tieneClave ? null : 'Para entrar también con tu correo',
          onTap: () => cambiarClave(context),
        ),
        if (c.tieneClave)
          _Fila(
            'Pregunta de recuperación',
            icono: KipuIcono.ayuda,
            tono: const Color(0xFF8B5CF6),
            sub: c.pregunta ?? 'Falta elegirla',
            onTap: () => cambiarPregunta(context),
          ),
      ]);
    },
  );
}

/// Devuelve true si de verdad se cerró la sesión.
Future<bool> pedirCerrarSesion(BuildContext context) async {
  if (await confirmar(
    context,
    '¿Cerrar sesión?',
    'Tus datos se quedan guardados en este equipo. Para volver a verlos, '
        'inicia sesión con la misma cuenta.',
    accion: 'Cerrar sesión',
  )) {
    await db.cerrarSesion();
    return true;
  }
  return false;
}

class _ItemMenu extends StatelessWidget {
  final KipuIcono icono;
  final Color tono;
  final String texto;
  final Widget? extra;
  final Color? color;
  final VoidCallback onTap;

  const _ItemMenu({
    required this.icono,
    required this.tono,
    required this.texto,
    required this.onTap,
    this.extra,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? KipuColores.tinta;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          children: [
            Cuadrito(icono, tono, tam: 32),
            const SizedBox(width: 14),
            Expanded(
              child: Text(texto, style: TextStyle(fontSize: 15, color: c)),
            ),
            ?extra,
          ],
        ),
      ),
    );
  }
}

/// Foto, nombre y correo del docente.
class _Quien extends StatelessWidget {
  const _Quien();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Cuenta?>(
      stream: db.verCuenta(),
      builder: (context, cuenta) => StreamBuilder<String?>(
        stream: db.verAjuste('nombre'),
        builder: (context, nombre) => StreamBuilder<String?>(
          stream: db.verAjuste('genero'),
          builder: (context, genero) {
            final n = (nombre.data?.isNotEmpty ?? false)
                ? nombre.data!
                : (cuenta.data?.nombre ?? '');
            return Row(
              children: [
                const FotoDocente(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n.isEmpty ? 'Docente' : 'Prof. $n',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (cuenta.data != null)
                        Text(
                          cuenta.data!.correo,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: KipuColores.gris,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PildoraPlan extends StatelessWidget {
  const _PildoraPlan();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Plan?>(
      stream: db.verPlan(),
      builder: (context, snap) {
        final p = snap.data;
        if (p == null) return const SizedBox.shrink();
        final dias = p.diasRestantes();
        final (texto, fondo, tinta) = p.vencido()
            ? (
                p.esPrueba ? 'Prueba terminada' : 'Plan vencido',
                const Color(0xFFFCE4E8),
                _rojo,
              )
            : p.esPrueba
            ? (
                'Prueba · $dias ${dias == 1 ? 'día' : 'días'}',
                const Color(0xFFFDE9DB),
                const Color(0xFFC25A16),
              )
            : (p.nombre, const Color(0xFFD9F4EC), const Color(0xFF16A37F));
        return _Pildora(texto, fondo, tinta);
      },
    );
  }
}

class _Pildora extends StatelessWidget {
  final String texto;
  final Color fondo;
  final Color tinta;
  const _Pildora(this.texto, this.fondo, this.tinta);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: fondo,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Text(
      texto,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: tinta),
    ),
  );
}

// ---------------------------------------------------------------- Mi cuenta

class MiCuenta extends StatelessWidget {
  const MiCuenta({super.key});

  @override
  Widget build(BuildContext context) {
    void ir(Widget w) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: const Text('Mi perfil')),
      body: LayoutBuilder(
        builder: (context, c) {
          final dos = c.maxWidth >= 960;
          final datos = [
            _Titulo(
              'MIS DATOS',
              accion: _Editar(() => ir(const EditarPerfil())),
            ),
            _MisDatos(onTap: () => ir(const EditarPerfil())),
            _Titulo(
              'DATOS PROFESIONALES',
              accion: _Editar(() => _editarProfesional(context)),
            ),
            const _Profesional(),
          ];
          final firma = [
            _Titulo(
              'MI FIRMA',
              accion: _Editar(() => _editarPieFirma(context)),
            ),
            const _MiFirma(),
            const Padding(
              padding: EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Text(
                'Tu firma, nombre, cargo y DNI salen al final de tus PDF de '
                'asistencia, registro, planificación y Necesitan apoyo.',
                style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
              ),
            ),
            if (cobrosActivos) ...[
              const _Titulo('MI PLAN'),
              const _TarjetaMiPlan(),
            ],
            const _Titulo('CUENTA'),
            const _Seguridad(),
            const SizedBox(height: 10),
            _Grupo([
              _Fila(
                'Términos de uso',
                icono: KipuIcono.libro,
                tono: const Color(0xFF2F7BFF),
                onTap: () => ir(const PantallaLegal(terminosUso)),
              ),
              _Fila(
                'Política de privacidad',
                icono: KipuIcono.candado,
                tono: const Color(0xFF00BFA5),
                onTap: () => ir(const PantallaLegal(politicaPrivacidad)),
              ),
              _Fila(
                'Cerrar sesión',
                icono: KipuIcono.salir,
                tono: colorSeccion('General'),
                onTap: () async {
                  // Si cancela, se queda en su perfil.
                  if (await pedirCerrarSesion(context) && context.mounted) {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                  }
                },
              ),
              _Fila(
                'Borrar mi cuenta',
                icono: KipuIcono.borrar,
                tono: const Color(0xFFFF3B4E),
                color: _rojo,
                sub: 'Borra tu cuenta y todos tus datos',
                onTap: () => _borrarCuenta(context),
              ),
            ]),
          ];
          return _Centrado(
            ancho: dos ? 1040 : 640,
            children: [
              const _Cabecera(),
              const SizedBox(height: 12),
              const _MisNumeros(),
              if (dos)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _columna(datos)),
                    const SizedBox(width: 16),
                    Expanded(child: _columna(firma)),
                  ],
                )
              else ...[
                ...datos,
                ...firma,
              ],
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _columna(List<Widget> hijos) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos);

  Future<void> _borrarCuenta(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const _DialogoBorrar(),
    );
    if (ok != true) return;
    // Primero las copias del equipo: también tienen datos de estudiantes.
    await copias.borrarTodoLocal();
    await db.borrarCuenta();
    if (context.mounted) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }
}

/// Para borrar hay que escribir BORRAR, así no pasa por accidente.
class _DialogoBorrar extends StatefulWidget {
  const _DialogoBorrar();

  @override
  State<_DialogoBorrar> createState() => _DialogoBorrarState();
}

class _DialogoBorrarState extends State<_DialogoBorrar> {
  final _texto = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final listo = _texto.text.trim().toUpperCase() == 'BORRAR';
    return DialogoKipu(
      icono: KipuIcono.borrar,
      color: _rojo,
      titulo: '¿Borrar tu cuenta?',
      contenido: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text.rich(
            TextSpan(
              style: TextStyle(height: 1.45),
              children: [
                TextSpan(text: 'Se borrarán tu cuenta y '),
                TextSpan(
                  text: 'todos tus datos',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text:
                      ': colegios, cursos, estudiantes, notas, asistencia, '
                      'configuración y las copias guardadas en este equipo. '
                      'Las copias en Google Drive se borran desde tu Drive. ',
                ),
                TextSpan(
                  text: 'No hay forma de recuperarlos después.',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          if (cobrosActivos) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6E8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Borrar la cuenta no cancela tu suscripción. Cancélala en '
                'Google Play › Pagos y suscripciones para que no te cobren.',
                style: TextStyle(fontSize: 13, color: Color(0xFF8A4B12)),
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'Escribe '),
                TextSpan(
                  text: 'BORRAR',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: ' para confirmar'),
              ],
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _texto,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'BORRAR'),
          ),
        ],
      ),
      acciones: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _rojo),
          onPressed: listo ? () => Navigator.pop(context, true) : null,
          child: const Text('Borrar todo'),
        ),
      ],
    );
  }
}

/// Foto grande, nombre, correo con la forma de entrar y desde cuándo usa
/// Kipu; con cobros activos, también la pastilla del plan.
class _Cabecera extends StatelessWidget {
  const _Cabecera();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
    ),
    child: StreamBuilder<Cuenta?>(
      stream: db.verCuenta(),
      builder: (context, c) => StreamBuilder<String?>(
        stream: db.verAjuste('nombre'),
        builder: (context, n) {
          final cuenta = c.data;
          final nombre = (n.data?.isNotEmpty ?? false)
              ? n.data!
              : (cuenta?.nombre ?? '');
          final (proveedor, tono) = switch (cuenta?.proveedor) {
            'google' => ('Google', const Color(0xFF2F7BFF)),
            'facebook' => ('Facebook', const Color(0xFF1877F2)),
            'demo' => ('Cuenta de prueba', const Color(0xFFFF9500)),
            _ => ('Correo', const Color(0xFF12C27E)),
          };
          return Column(
            children: [
              const FotoDocente(tamano: 96),
              const SizedBox(height: 12),
              Text(
                nombre.isEmpty ? 'Docente' : 'Prof. $nombre',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: KipuColores.tinta,
                ),
              ),
              if (cuenta != null) ...[
                const SizedBox(height: 2),
                Text(
                  cuenta.correo,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: KipuColores.gris),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _Pildora(
                      'Entraste con $proveedor',
                      tono.withValues(alpha: .12),
                      tono,
                    ),
                    _Pildora(
                      'En Kipu desde '
                      '${DateFormat('MMMM y', 'es').format(cuenta.creada)}',
                      const Color(0xFFF1F2F7),
                      KipuColores.gris,
                    ),
                    if (cobrosActivos) const _PildoraPlan(),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

/// Colegios, cursos y estudiantes del docente; llevan a Mis cursos, como
/// en Inicio.
class _MisNumeros extends StatelessWidget {
  const _MisNumeros();

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: db.verResumen(),
    builder: (context, snap) {
      final r = snap.data;
      final items = [
        (KipuIcono.colegio, r?.colegios ?? 0, 'Colegios'),
        (KipuIcono.cursos, r?.cursos ?? 0, 'Cursos'),
        (KipuIcono.estudiantes, r?.estudiantes ?? 0, 'Estudiantes'),
      ];
      return Row(
        children: [
          for (final (i, it) in items.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: _Tocable(
                onTap: () {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  irASeccion('Mis cursos');
                },
                child: Column(
                  children: [
                    Cuadrito(it.$1, colorSeccion(it.$3), tam: 34),
                    const SizedBox(height: 8),
                    Text(
                      '${it.$2}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: KipuColores.tinta,
                      ),
                    ),
                    Text(
                      it.$3,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: KipuColores.gris,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _Tocable extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  const _Tocable({required this.child, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );
}

/// Botón «Editar» de fondo suave, a la derecha del título de cada grupo.
class _Editar extends StatelessWidget {
  final VoidCallback onTap;
  const _Editar(this.onTap);

  @override
  Widget build(BuildContext context) => Material(
    color: Color.lerp(ColorAccion.editar, Colors.white, .88),
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            KipuIcon(KipuIcono.editar, size: 14, color: ColorAccion.editar),
            SizedBox(width: 6),
            Text(
              'Editar',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ColorAccion.editar,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FilaDato extends StatelessWidget {
  final String clave;
  final KipuIcono icono;
  final Color tono;
  final String titulo;
  final String Function(String) mostrar;
  final VoidCallback onTap;

  const _FilaDato(
    this.clave,
    this.icono,
    this.tono,
    this.titulo,
    this.mostrar, {
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
    stream: db.verAjuste(clave),
    builder: (context, v) {
      final vacio = (v.data ?? '').isEmpty;
      return _FilaValor(
        icono: icono,
        tono: tono,
        titulo: titulo,
        onTap: onTap,
        valor: Text(
          vacio ? 'Agregar' : mostrar(v.data!),
          textAlign: TextAlign.end,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: vacio ? FontWeight.w500 : FontWeight.w600,
            color: vacio ? KipuColores.morado : KipuColores.tinta,
          ),
        ),
      );
    },
  );
}

class _FilaValor extends StatelessWidget {
  final KipuIcono icono;
  final Color tono;
  final String titulo;
  final Widget valor;
  final VoidCallback onTap;

  const _FilaValor({
    required this.icono,
    required this.tono,
    required this.titulo,
    required this.valor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Cuadrito(icono, tono, tam: 32),
          const SizedBox(width: 14),
          Text(titulo, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 12),
          Expanded(
            child: Align(alignment: Alignment.centerRight, child: valor),
          ),
        ],
      ),
    ),
  );
}

class _MisDatos extends StatelessWidget {
  final VoidCallback onTap;
  const _MisDatos({required this.onTap});

  @override
  Widget build(BuildContext context) => _Grupo([
    _FilaDato(
      'genero',
      KipuIcono.sonrisa,
      const Color(0xFF8B5CF6),
      'Te saludamos como',
      (g) => g == 'profesora' ? 'Profesora' : 'Profesor',
      onTap: onTap,
    ),
    _FilaDato(
      'cumple',
      KipuIcono.cumple,
      const Color(0xFFFF3B7F),
      'Cumpleaños',
      (c) {
        final d = DateTime.tryParse(c);
        return d == null ? '—' : textoCumple(d);
      },
      onTap: onTap,
    ),
    _FilaDato(
      'celular',
      KipuIcono.celular,
      const Color(0xFF12C27E),
      'Celular',
      (c) => c,
      onTap: onTap,
    ),
    _FilaDato(
      'lugar',
      KipuIcono.ubicacion,
      const Color(0xFFFF9500),
      'Ciudad',
      (c) => c,
      onTap: onTap,
    ),
  ]);
}

/// Especialidad, nivel, DNI y años de experiencia (salen en los PDF).
class _Profesional extends StatelessWidget {
  const _Profesional();

  @override
  Widget build(BuildContext context) {
    void editar() => _editarProfesional(context);
    return _Grupo([
      _FilaDato(
        'especialidad',
        KipuIcono.libro,
        const Color(0xFF2F7BFF),
        'Especialidad',
        (v) => v,
        onTap: editar,
      ),
      _FilaDato(
        'nivel',
        KipuIcono.colegio,
        const Color(0xFF7DBA2E),
        'Nivel',
        (v) => v,
        onTap: editar,
      ),
      _FilaDato(
        'dni',
        KipuIcono.llave,
        const Color(0xFF5B6B8C),
        'DNI',
        (v) => v,
        onTap: editar,
      ),
      _FilaDato(
        'experiencia',
        KipuIcono.estrella,
        const Color(0xFFF5B400),
        'Experiencia',
        (v) => v == '1' ? '1 año' : '$v años',
        onTap: editar,
      ),
    ]);
  }
}

const nivelesDocente = ['Inicial', 'Primaria', 'Secundaria', 'Superior'];

Future<void> _editarProfesional(BuildContext context) async {
  final esp = TextEditingController(text: await db.leerAjuste('especialidad'));
  final dni = TextEditingController(text: await db.leerAjuste('dni'));
  final exp = TextEditingController(text: await db.leerAjuste('experiencia'));
  var nivel = await db.leerAjuste('nivel') ?? '';
  if (!context.mounted) return;
  await ventanaCentrada<void>(
    context: context,
    ancho: 460,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Cuadrito(KipuIcono.libro, const Color(0xFF2F7BFF), tam: 42),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Datos profesionales',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Todo es opcional. Tu DNI sale bajo tu firma en los PDF.',
              style: TextStyle(color: KipuColores.gris, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: esp,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Especialidad o área',
                hintText: 'Ej.: Ciencia y Tecnología',
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'NIVEL',
              style: TextStyle(
                fontSize: 11.5,
                letterSpacing: .6,
                fontWeight: FontWeight.w600,
                color: KipuColores.gris,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final n in nivelesDocente)
                  ChoiceChip(
                    label: Text(n),
                    selected: nivel == n,
                    onSelected: (s) => set(() => nivel = s ? n : ''),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: dni,
                    keyboardType: TextInputType.number,
                    maxLength: 8,
                    decoration: const InputDecoration(
                      labelText: 'DNI',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: exp,
                    keyboardType: TextInputType.number,
                    maxLength: 2,
                    decoration: const InputDecoration(
                      labelText: 'Años de experiencia',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () async {
                      await db.guardarProfesional(
                        especialidad: esp.text,
                        nivel: nivel,
                        dni: dni.text.replaceAll(RegExp(r'\D'), ''),
                        experiencia: exp.text.replaceAll(RegExp(r'\D'), ''),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Guardar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Muestra la firma guardada; al tocarla se abre el editor.
class _MiFirma extends StatelessWidget {
  const _MiFirma();

  @override
  Widget build(BuildContext context) => const _Grupo([_VistaPieFirma()]);
}

/// Cómo se verá el pie de firma en los PDF: firma, línea, nombre, cargo y
/// DNI. Al tocarla se edita.
class _VistaPieFirma extends StatelessWidget {
  const _VistaPieFirma();

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, String>>(
    stream: db.verPieFirma(),
    builder: (context, a) => StreamBuilder<Uint8List?>(
      stream: db.verFirma(),
      builder: (context, f) {
        final d = a.data ?? const {};
        final p = pieFirmaDe(d);
        return InkWell(
          onTap: () => _editarPieFirma(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: _PieFirma(
              firma: f.data,
              nombre: p.$1,
              cargo: p.$2,
              dni: p.$3,
            ),
          ),
        );
      },
    ),
  );
}

/// Nombre, cargo y DNI que saldrán, con lo que ponga el perfil por defecto.
(String, String, String) pieFirmaDe(Map<String, String> d) {
  final propio = (d['nombre_firma'] ?? '').trim();
  final cargo = (d['cargo_firma'] ?? '').trim();
  return (
    propio.isNotEmpty ? propio : (d['nombre'] ?? '').trim(),
    cargo.isNotEmpty ? cargo : 'Docente',
    (d['dni'] ?? '').trim(),
  );
}

/// El bloque de firma tal como sale en el PDF.
class _PieFirma extends StatelessWidget {
  final Uint8List? firma;
  final String nombre;
  final String cargo;
  final String dni;
  const _PieFirma({
    required this.firma,
    required this.nombre,
    required this.cargo,
    required this.dni,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
    decoration: BoxDecoration(
      color: const Color(0xFFF7F7FB),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE9E9F1)),
    ),
    child: Column(
      children: [
        Row(
          children: [
            const KipuIcon(KipuIcono.ojo, size: 14, color: KipuColores.gris),
            const SizedBox(width: 6),
            const Text(
              'Así sale en tus PDF',
              style: TextStyle(
                fontSize: 11.5,
                letterSpacing: .3,
                fontWeight: FontWeight.w600,
                color: KipuColores.gris,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 52,
          child: firma == null
              ? const Center(
                  child: Text(
                    'Sin firma',
                    style: TextStyle(
                      fontStyle: FontStyle.italic,
                      color: Color(0xFFB4B2C2),
                    ),
                  ),
                )
              : Image.memory(firma!, fit: BoxFit.contain),
        ),
        Container(
          height: 1.2,
          margin: const EdgeInsets.symmetric(horizontal: 40),
          color: KipuColores.tinta.withValues(alpha: .55),
        ),
        const SizedBox(height: 6),
        Text(
          nombre.isEmpty ? 'Tu nombre' : nombre,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: KipuColores.tinta,
          ),
        ),
        Text(
          cargo,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: KipuColores.gris),
        ),
        if (dni.isNotEmpty)
          Text(
            'DNI $dni',
            style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
          ),
      ],
    ),
  );
}

const _titulosFirma = ['Prof.', 'Lic.', 'Mg.', 'Dr.', 'Dra.', 'Ing.'];

/// Edita el pie de firma: firma, título y nombre, cargo y DNI, con vista
/// previa de cómo sale en los PDF.
Future<void> _editarPieFirma(BuildContext context) async {
  final d = await db.verPieFirma().first;
  final firmaAntes = await db.verFirma().first;
  var firma = firmaAntes;
  final perfil = (d['nombre'] ?? '').trim();
  final guardado = (d['nombre_firma'] ?? '').trim();

  // Separa el título del nombre: «Lic. Lucía Ramos» → «Lic.» + «Lucía Ramos».
  String? titulo = 'Prof.';
  var otroTitulo = false;
  var soloNombre = perfil;
  if (guardado.isNotEmpty) {
    final m = RegExp(r'^(\S+\.)\s+(.*)$').firstMatch(guardado);
    if (m == null) {
      titulo = null;
      soloNombre = guardado;
    } else {
      titulo = m.group(1);
      soloNombre = m.group(2)!;
      otroTitulo = !_titulosFirma.contains(titulo);
    }
  }
  final tituloLibre = TextEditingController(text: otroTitulo ? titulo : '');
  final nombre = TextEditingController(text: soloNombre);

  final cargoGuardado = (d['cargo_firma'] ?? '').trim();
  var otroCargo = cargoGuardado.isNotEmpty && cargoGuardado != 'Docente';
  final cargo = TextEditingController(text: otroCargo ? cargoGuardado : '');
  final dni = TextEditingController(text: d['dni'] ?? '');
  if (!context.mounted) return;

  String tituloFinal() => otroTitulo ? tituloLibre.text.trim() : (titulo ?? '');
  String nombreFinal() {
    final n = nombre.text.trim().isEmpty ? perfil : nombre.text.trim();
    final t = tituloFinal();
    return t.isEmpty ? n : '$t $n';
  }

  String cargoFinal() =>
      otroCargo && cargo.text.trim().isNotEmpty ? cargo.text.trim() : 'Docente';

  Widget etiqueta(String s) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      s,
      style: const TextStyle(
        fontSize: 11.5,
        letterSpacing: .6,
        fontWeight: FontWeight.w600,
        color: KipuColores.gris,
      ),
    ),
  );

  Widget chip(String texto, bool elegido, VoidCallback alTocar) => ChoiceChip(
    label: Text(texto),
    showCheckmark: false,
    visualDensity: VisualDensity.compact,
    selected: elegido,
    onSelected: (_) => alTocar(),
  );

  final guardo = await ventanaCentrada<bool>(
    context: context,
    ancho: 480,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Cuadrito(KipuIcono.ficha, const Color(0xFF8B5CF6), tam: 42),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Pie de firma',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Sale al final de todos tus PDF.',
              style: TextStyle(color: KipuColores.gris, fontSize: 13),
            ),
            const SizedBox(height: 14),
            _PieFirma(
              firma: firma,
              nombre: nombreFinal(),
              cargo: cargoFinal(),
              dni: dni.text.replaceAll(RegExp(r'\D'), ''),
            ),
            const SizedBox(height: 18),
            etiqueta('FIRMA'),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await editarFirma(ctx);
                      final nueva = await db.verFirma().first;
                      set(() => firma = nueva);
                    },
                    icon: const KipuIcon(KipuIcono.editar, size: 18),
                    label: Text(
                      firma == null ? 'Agregar firma' : 'Cambiar firma',
                    ),
                  ),
                ),
                if (firma != null) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () async {
                      await db.guardarFirma(null);
                      set(() => firma = null);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFE5484D),
                    ),
                    child: const Text('Quitar'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 18),
            etiqueta('TÍTULO'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in _titulosFirma)
                  chip(
                    t,
                    !otroTitulo && titulo == t,
                    () => set(() {
                      otroTitulo = false;
                      titulo = titulo == t ? null : t;
                    }),
                  ),
                chip(
                  'Otro',
                  otroTitulo,
                  () => set(() => otroTitulo = !otroTitulo),
                ),
              ],
            ),
            if (otroTitulo) ...[
              const SizedBox(height: 10),
              TextField(
                controller: tituloLibre,
                autofocus: true,
                onChanged: (_) => set(() {}),
                decoration: const InputDecoration(
                  hintText: 'Escribe tu título: Bach., Psic., Arq.…',
                ),
              ),
            ],
            const SizedBox(height: 18),
            etiqueta('NOMBRE'),
            TextField(
              controller: nombre,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => set(() {}),
              decoration: InputDecoration(
                hintText: perfil.isEmpty ? 'Tu nombre' : perfil,
              ),
            ),
            const SizedBox(height: 18),
            etiqueta('CARGO'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                chip('Docente', !otroCargo, () => set(() => otroCargo = false)),
                chip('Otro', otroCargo, () => set(() => otroCargo = true)),
              ],
            ),
            if (otroCargo) ...[
              const SizedBox(height: 10),
              TextField(
                controller: cargo,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => set(() {}),
                decoration: const InputDecoration(
                  hintText: 'Escribe tu cargo: Profesora, Directora, Bióloga…',
                ),
              ),
            ],
            const SizedBox(height: 18),
            etiqueta('DNI (OPCIONAL)'),
            TextField(
              controller: dni,
              keyboardType: TextInputType.number,
              maxLength: 8,
              onChanged: (_) => set(() {}),
              decoration: const InputDecoration(
                hintText: '8 dígitos',
                counterText: '',
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () async {
                      await db.guardarPieFirma(
                        nombre: nombreFinal(),
                        cargo: otroCargo ? cargo.text : '',
                        dni: dni.text,
                      );
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    },
                    child: const Text('Guardar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  // «Cancelar» también deshace el cambio o el borrado de la firma.
  if (guardo != true && !identical(firma, firmaAntes)) {
    await db.guardarFirma(firmaAntes);
  }
}

/// Grupo blanco de filas con separadores que empiezan después del ícono.
class _Grupo extends StatelessWidget {
  final List<Widget> filas;
  const _Grupo(this.filas);

  @override
  // Material (y no Container) para que el resaltado al pulsar quede dentro
  // de las esquinas redondeadas.
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < filas.length; i++) ...[
          if (i > 0)
            const Divider(
              height: 1,
              thickness: 1,
              indent: 60,
              color: Color(0xFFEDEDF3),
            ),
          filas[i],
        ],
      ],
    ),
  );
}

/// Abre la página de suscripciones de Google Play.
Future<void> abrirSuscripcionesPlay() => launchUrl(
  Uri.parse('https://play.google.com/store/account/subscriptions'),
  mode: LaunchMode.externalApplication,
);

class _TarjetaMiPlan extends StatelessWidget {
  const _TarjetaMiPlan();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Plan?>(
      stream: db.verPlan(),
      builder: (context, snap) {
        final p = snap.data;
        if (p == null) return const SizedBox.shrink();
        final dias = p.diasRestantes();
        final fin = DateFormat("d 'de' MMMM", 'es').format(p.fin);
        final sub = p.vencido()
            ? (p.esPrueba
                  ? 'Tu prueba terminó el $fin. Elige un plan para seguir.'
                  : 'Tu plan venció el $fin.')
            : p.esPrueba
            ? 'Te quedan $dias de ${p.diasTotales} días · termina el $fin'
            : 'Activo hasta el $fin';
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.nombre,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            sub,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: KipuColores.gris,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const _PildoraPlan(),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: dias / p.diasTotales,
                    minHeight: 7,
                    backgroundColor: KipuColores.moradoClaro,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PantallaPlanes()),
                  ),
                  child: Text(p.esPrueba ? 'Ver planes' : 'Cambiar de plan'),
                ),
                if (!p.esPrueba) ...[
                  const SizedBox(height: 4),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Gestionar o cancelar suscripción'),
                    subtitle: const Text(
                      'Se hace en Google Play › Pagos y suscripciones',
                    ),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: abrirSuscripcionesPlay,
                  ),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Cuando compres un plan podrás cancelarlo cuando quieras '
                      'en Google Play › Pagos y suscripciones.',
                      style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ Planes

class PantallaPlanes extends StatelessWidget {
  const PantallaPlanes({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Planes Kipu')),
      body: const _Centrado(
        children: [
          Text(
            'Todo Kipu: cursos, asistencia, notas, horario, planificación y '
            'reportes.',
            style: TextStyle(color: KipuColores.gris, fontSize: 15),
          ),
          SizedBox(height: 16),
          SelectorPlanes(),
        ],
      ),
    );
  }
}

/// Tarjetas anual y mensual con el botón de comprar. Se usa en la pantalla de
/// planes y justo después de crear la cuenta.
class SelectorPlanes extends StatefulWidget {
  const SelectorPlanes({super.key});

  @override
  State<SelectorPlanes> createState() => _SelectorPlanesState();
}

class _SelectorPlanesState extends State<SelectorPlanes> {
  String _elegido = 'anual';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TarjetaPlan(
          titulo: 'Anual',
          precio: 'S/ $precioAnual',
          periodo: 'al año · S/ ${precioAnual ~/ 12} al mes',
          etiqueta: 'Ahorra 33%',
          elegido: _elegido == 'anual',
          onTap: () => setState(() => _elegido = 'anual'),
        ),
        const SizedBox(height: 10),
        _TarjetaPlan(
          titulo: 'Mensual',
          precio: 'S/ $precioMensual',
          periodo: 'al mes',
          elegido: _elegido == 'mensual',
          onTap: () => setState(() => _elegido = 'mensual'),
        ),
        const SizedBox(height: 14),
        for (final t in const [
          'Úsalo en tu celular y en tu PC',
          'Copia de tus datos en Google Drive (próximamente)',
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                const KipuIcon(
                  KipuIcono.check,
                  size: 18,
                  color: Color(0xFF16A37F),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(t, style: const TextStyle(fontSize: 14.5)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: () => avisarPagosPronto(context),
          child: Text(
            _elegido == 'anual' ? 'Comprar plan anual' : 'Comprar plan mensual',
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Text.rich(
            TextSpan(
              style: TextStyle(fontSize: 13, height: 1.45),
              children: [
                TextSpan(
                  text: 'Sobre tu suscripción: ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text:
                      'el pago se hace con Google Play y se renueva solo cada '
                      'mes o cada año. Puedes cancelarla cuando quieras en ',
                ),
                TextSpan(
                  text: 'Google Play › Pagos y suscripciones',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text:
                      '; sigues usando Kipu hasta el final del periodo pagado.',
                ),
              ],
            ),
          ),
        ),
        TextButton(
          onPressed: () => avisarPagosPronto(context),
          child: const Text('¿Ya pagaste en otro equipo? Restaurar compra'),
        ),
      ],
    );
  }
}

/// Los cobros con Google Play se conectan cuando la app esté publicada.
Future<void> avisarPagosPronto(BuildContext context) => showDialog(
  context: context,
  builder: (ctx) => DialogoKipu(
    icono: KipuIcono.aviso,
    color: KipuColores.morado,
    titulo: 'Pagos muy pronto',
    contenido: const Text(
      'Los pagos con Google Play se activarán cuando Kipu esté publicado en '
      'Play Store. Mientras tanto puedes usar tu prueba gratis.',
    ),
    acciones: [
      FilledButton(
        onPressed: () => Navigator.pop(ctx),
        child: const Text('Entendido'),
      ),
    ],
  ),
);

class _TarjetaPlan extends StatelessWidget {
  final String titulo;
  final String precio;
  final String periodo;
  final String? etiqueta;
  final bool elegido;
  final VoidCallback onTap;

  const _TarjetaPlan({
    required this.titulo,
    required this.precio,
    required this.periodo,
    required this.elegido,
    required this.onTap,
    this.etiqueta,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: elegido ? KipuColores.morado : const Color(0xFFE3E2EE),
            width: elegido ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (etiqueta != null)
                  _Pildora(
                    etiqueta!,
                    const Color(0xFFD9F4EC),
                    const Color(0xFF16A37F),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: precio,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(
                    text: '  $periodo',
                    style: const TextStyle(
                      fontSize: 14,
                      color: KipuColores.gris,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- Legal

class PantallaLegal extends StatelessWidget {
  final DocumentoLegal documento;
  const PantallaLegal(this.documento, {super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(documento.titulo)),
      body: _Centrado(
        children: [
          Text(
            'Última actualización: $actualizacionLegal',
            style: const TextStyle(color: KipuColores.gris, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(documento.intro, style: const TextStyle(height: 1.5)),
                  for (final s in documento.secciones) ...[
                    const SizedBox(height: 18),
                    Text(
                      s.titulo,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    for (final p in s.parrafos)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(p, style: const TextStyle(height: 1.5)),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- Comunes

class _Centrado extends StatelessWidget {
  final List<Widget> children;
  final double ancho;
  const _Centrado({required this.children, this.ancho = 640});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: ancho),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: children,
        ),
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  final String texto;
  final Widget? accion;
  const _Titulo(this.texto, {this.accion});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(8, 22, 4, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              letterSpacing: .8,
              color: KipuColores.gris,
            ),
          ),
        ),
        ?accion,
      ],
    ),
  );
}

class _Fila extends StatelessWidget {
  final String texto;
  final KipuIcono icono;
  final Color tono;
  final String? sub;
  final Color? color;
  final VoidCallback onTap;
  const _Fila(
    this.texto, {
    required this.icono,
    required this.tono,
    required this.onTap,
    this.sub,
    this.color,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Cuadrito(icono, tono, tam: 32),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  texto,
                  style: TextStyle(
                    fontSize: 15,
                    color: color ?? KipuColores.tinta,
                  ),
                ),
                if (sub != null)
                  Text(
                    sub!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: KipuColores.gris,
                    ),
                  ),
              ],
            ),
          ),
          const KipuIcon(KipuIcono.derecha, size: 18, color: KipuColores.gris),
        ],
      ),
    ),
  );
}
