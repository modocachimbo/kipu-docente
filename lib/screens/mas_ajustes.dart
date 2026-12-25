import 'package:flutter/material.dart';

import '../data/preferencias.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';
import 'pin.dart';

/// Configuración › General › Más ajustes: tamaño de letra y PIN.
class MasAjustes extends StatelessWidget {
  const MasAjustes({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Más ajustes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Caja(
                    icono: KipuIcono.notas,
                    color: const Color(0xFF2F7BFF),
                    titulo: 'Tamaño de letra',
                    detalle: 'Cambia la letra de toda la app',
                    child: ValueListenableBuilder<double>(
                      valueListenable: escalaLetra,
                      builder: (context, escala, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Tamanos(escala: escala),
                          const SizedBox(height: 14),
                          const _Muestra(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  StreamBuilder<bool>(
                    stream: db.verHayPin(),
                    builder: (context, snap) {
                      final hay = snap.data ?? false;
                      return _Caja(
                        icono: KipuIcono.candado,
                        color: const Color(0xFF12A58C),
                        titulo: 'Bloqueo con PIN',
                        detalle: hay
                            ? 'Activado: Kipu pide tu PIN al abrirse'
                            : 'Pide 4 números al abrir Kipu, para que nadie '
                                  'más vea las notas de tus estudiantes',
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _Accion(
                              hay ? KipuIcono.editar : KipuIcono.candado,
                              hay ? 'Cambiar PIN' : 'Poner PIN',
                              hay ? ColorAccion.editar : ColorAccion.agregar,
                              () => _ponerPin(context),
                            ),
                            if (hay)
                              _Accion(
                                KipuIcono.borrar,
                                'Quitar PIN',
                                ColorAccion.borrar,
                                () => _quitarPin(context),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _ponerPin(BuildContext context) async {
    final hay = await db.hayPin();
    if (!context.mounted) return;
    if (hay) {
      final ok = await pedirPin(context, 'Escribe tu PIN actual');
      if (ok != true || !context.mounted) return;
    }
    final pin = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const NuevoPin()),
    );
    if (pin == null) return;
    await db.guardarPin(pin);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('PIN guardado')));
    }
  }

  Future<void> _quitarPin(BuildContext context) async {
    final ok = await pedirPin(context, 'Escribe tu PIN para quitarlo');
    if (ok != true) return;
    await db.quitarPin();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('PIN quitado')));
    }
  }
}

/// Los tamaños de letra en un solo bloque, cada «A» en su tamaño.
class _Tamanos extends StatelessWidget {
  final double escala;
  const _Tamanos({required this.escala});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: KipuColores.fondo,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        for (final (nombre, e) in tamanosLetra)
          Expanded(
            child: Builder(
              builder: (context) {
                final on = (escala - e).abs() < .01;
                final color = on ? Colors.white : KipuColores.tinta;
                return Semantics(
                  button: true,
                  selected: on,
                  child: Material(
                    color: on ? KipuColores.morado : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => db.guardarEscalaLetra(e),
                      // Los botones no crecen con la letra: así no se mueven.
                      child: MediaQuery.withNoTextScaling(
                        child: SizedBox(
                          height: 70,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                height: 32,
                                child: Center(
                                  child: Text(
                                    'A',
                                    style: TextStyle(
                                      fontSize: 20 * e,
                                      height: 1,
                                      fontWeight: FontWeight.w700,
                                      color: color,
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                nombre,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: on
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: color,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    ),
  );
}

/// Un pedacito del registro para ver cómo queda la letra.
class _Muestra extends StatelessWidget {
  const _Muestra();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE6E7F0), width: 1.5),
    ),
    child: const Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quispe Mamani, Luz',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              Text(
                'Así se verán los textos de Kipu',
                style: TextStyle(fontSize: 13, color: KipuColores.gris),
              ),
            ],
          ),
        ),
        SizedBox(width: 12),
        Text(
          '17',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1C9BD8),
          ),
        ),
      ],
    ),
  );
}

/// Botón de fondo suave.
class _Accion extends StatelessWidget {
  final KipuIcono icono;
  final String texto;
  final Color color;
  final VoidCallback onTap;
  const _Accion(this.icono, this.texto, this.color, this.onTap);

  @override
  Widget build(BuildContext context) => Material(
    color: Color.lerp(color, Colors.white, .88),
    borderRadius: BorderRadius.circular(13),
    child: InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            KipuIcon(icono, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              texto,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Tarjeta de un ajuste con su ícono de color.
class _Caja extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String titulo;
  final String detalle;
  final Widget child;
  const _Caja({
    required this.icono,
    required this.color,
    required this.titulo,
    required this.detalle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Cuadrito(icono, color, tam: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    detalle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: KipuColores.gris,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}
