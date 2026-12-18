import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../data/cuenta.dart';
import '../main.dart';
import '../theme.dart';
import 'cuadrito.dart';
import 'kipu_icono.dart';
import 'ventana.dart';

/// Ventana para dibujar la firma con el dedo o el mouse, o subir una foto.
/// Se guarda como PNG transparente y sale en los PDF sobre la línea de firma.
Future<void> editarFirma(BuildContext context) => ventanaCentrada<void>(
  context: context,
  ancho: 520,
  builder: (_) => const _EditorFirma(),
);

class _EditorFirma extends StatefulWidget {
  const _EditorFirma();

  @override
  State<_EditorFirma> createState() => _EditorFirmaState();
}

class _EditorFirmaState extends State<_EditorFirma> {
  final _trazos = <List<Offset>>[];
  Size _lienzo = Size.zero;
  Uint8List? _foto;
  bool _guardando = false;

  bool get _vacio => _foto == null && _trazos.every((t) => t.length < 2);

  Future<void> _subirFoto() async {
    final f = await FilePicker.pickFile(type: FileType.image);
    if (f == null) return;
    final bytes = await f.xFile.readAsBytes();
    setState(() {
      _foto = bytes;
      _trazos.clear();
    });
  }

  /// Dibuja los trazos al doble de tamaño sobre fondo transparente.
  Future<Uint8List> _png() async {
    const escala = 2.0;
    final grabadora = ui.PictureRecorder();
    final lienzo = Canvas(grabadora);
    lienzo.scale(escala);
    _PintorFirma(_trazos).paint(lienzo, _lienzo);
    final imagen = await grabadora.endRecording().toImage(
      (_lienzo.width * escala).ceil(),
      (_lienzo.height * escala).ceil(),
    );
    final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
    return datos!.buffer.asUint8List();
  }

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    final png = _foto ?? await _png();
    await db.guardarFirma(png);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Cuadrito(KipuIcono.editar, const Color(0xFF2F7BFF), tam: 42),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Mi firma',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Fírmala aquí con el dedo o el mouse, o sube una foto de tu firma '
            'en papel blanco. Saldrá en tus PDF de asistencia, registro y '
            'planificación.',
            style: TextStyle(color: KipuColores.gris, fontSize: 13),
          ),
          const SizedBox(height: 14),
          AspectRatio(
            aspectRatio: 2.4,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF8F8FB),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE3E3EC)),
              ),
              clipBehavior: Clip.antiAlias,
              child: LayoutBuilder(
                builder: (context, c) {
                  _lienzo = c.biggest;
                  if (_foto != null) {
                    return Padding(
                      padding: const EdgeInsets.all(12),
                      child: Image.memory(_foto!, fit: BoxFit.contain),
                    );
                  }
                  return Stack(
                    children: [
                      // Línea guía, como en un papel.
                      Positioned(
                        left: 24,
                        right: 24,
                        bottom: c.maxHeight * .28,
                        child: Container(
                          height: 1,
                          color: const Color(0xFFD5D5E0),
                        ),
                      ),
                      if (_vacio)
                        const Center(
                          child: Text(
                            'Firma aquí',
                            style: TextStyle(
                              color: Color(0xFFB5B5C5),
                              fontSize: 16,
                            ),
                          ),
                        ),
                      GestureDetector(
                        onPanStart: (d) =>
                            setState(() => _trazos.add([d.localPosition])),
                        onPanUpdate: (d) =>
                            setState(() => _trazos.last.add(d.localPosition)),
                        child: CustomPaint(
                          painter: _PintorFirma(_trazos),
                          size: Size.infinite,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TextButton.icon(
                onPressed: _vacio
                    ? null
                    : () => setState(() {
                        _trazos.clear();
                        _foto = null;
                      }),
                icon: const KipuIcon(KipuIcono.borrar, size: 18),
                label: const Text('Borrar'),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _subirFoto,
                icon: const KipuIcon(KipuIcono.camara, size: 18),
                label: const Text('Subir foto'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _vacio || _guardando ? null : _guardar,
                  child: const Text('Guardar firma'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PintorFirma extends CustomPainter {
  final List<List<Offset>> trazos;
  _PintorFirma(this.trazos);

  @override
  void paint(Canvas canvas, Size size) {
    final lapiz = Paint()
      ..color = const Color(0xFF1B2A6B)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final t in trazos) {
      if (t.length < 2) continue;
      final camino = Path()..moveTo(t.first.dx, t.first.dy);
      for (var i = 1; i < t.length - 1; i++) {
        // Curvas suaves entre puntos medios.
        final m = (t[i] + t[i + 1]) / 2;
        camino.quadraticBezierTo(t[i].dx, t[i].dy, m.dx, m.dy);
      }
      camino.lineTo(t.last.dx, t.last.dy);
      canvas.drawPath(camino, lapiz);
    }
  }

  @override
  bool shouldRepaint(_PintorFirma old) => true;
}

/// Vista pequeña de la firma guardada (o «Agregar» si no hay).
class VistaFirma extends StatelessWidget {
  const VistaFirma({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<Uint8List?>(
    stream: db.verFirma(),
    builder: (context, s) => s.data == null
        ? Text(
            'Agregar',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
              color: KipuColores.morado,
            ),
          )
        : SizedBox(
            height: 30,
            width: 90,
            child: Image.memory(s.data!, fit: BoxFit.contain),
          ),
  );
}
