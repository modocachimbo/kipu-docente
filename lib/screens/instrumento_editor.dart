import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';

import '../data/cneb.dart';
import '../data/columnas.dart';
import '../data/database.dart';
import '../data/evaluacion_db.dart';
import '../data/instrumentos.dart';
import '../data/paises.dart';
import '../data/registro.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';
import 'cursos.dart' show confirmar;
import 'evaluacion.dart' show colorNivel, numeroCorto;

const _linea = Color(0xFFE6E7F0);
const _rojo = Color(0xFFC2334A);

double? _leerNumero(String s) =>
    double.tryParse(s.replaceAll(',', '.').replaceAll('%', '').trim());

// ═════════════════════════════ EDITOR ═════════════════════════════

/// Crear o editar una rúbrica, lista de cotejo o escala de valoración.
/// Devuelve el instrumento al guardar, o null si se cancela.
class EditorInstrumento extends StatefulWidget {
  final Instrumento inicial;
  final bool nuevo;
  const EditorInstrumento({
    super.key,
    required this.inicial,
    this.nuevo = false,
  });

  @override
  State<EditorInstrumento> createState() => _EditorInstrumentoState();
}

class _EditorInstrumentoState extends State<EditorInstrumento> {
  late Instrumento _x = widget.inicial;
  bool _cambios = false;
  bool _saliendo = false;
  List<String> _errores = const [];

  /// Sube cuando se reemplazan varios campos de golpe (una plantilla de
  /// niveles, mover filas) para que los campos de texto se redibujen.
  int _v = 0;

  /// Lo último que se agregó: su campo de texto se abre listo para escribir.
  String? _nuevo;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool get _rubrica => _x.tipo == TipoInstrumento.rubrica;
  bool get _cotejo => _x.tipo == TipoInstrumento.cotejo;
  bool get _prueba => _x.tipo == TipoInstrumento.prueba;

  void _set(Instrumento n, {bool refrescar = false}) {
    // «Deshacer» solo vale para el último cambio.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      _x = n;
      _cambios = true;
      _errores = const [];
      if (refrescar) _v++;
    });
  }

  /// Quita algo y ofrece «Deshacer», porque se pierde lo escrito.
  void _quitar(Instrumento n, String mensaje) {
    final antes = _x;
    _set(n, refrescar: true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        persist: false,
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () {
            if (mounted) _set(antes, refrescar: true);
          },
        ),
      ),
    );
  }

  void _agregar(ItemInstrumento it) {
    _nuevo = it.id;
    _set(_x.copiar(items: [..._x.items, it]));
  }

  void _duplicarItem(int i) {
    final it = _x.items[i];
    final copia = ItemInstrumento(
      id: nuevoId(),
      texto: it.texto,
      peso: it.peso,
      descriptores: it.descriptores,
      opciones: it.opciones,
      clave: it.clave,
    );
    _nuevo = copia.id;
    _set(
      _x.copiar(items: [..._x.items]..insert(i + 1, copia)),
      refrescar: true,
    );
  }

  void _item(int i, ItemInstrumento it) =>
      _set(_x.copiar(items: [..._x.items]..[i] = it));

  void _agregarItem() {
    final n = _x.items.length;
    if (_prueba) {
      // Copia el tipo de la última pregunta para ir más rápido.
      final ultima = _x.items.lastOrNull;
      _agregar(
        ItemInstrumento(
          id: nuevoId(),
          texto: '',
          peso: ultima?.peso ?? 2,
          opciones: ultima?.opciones ?? 4,
        ),
      );
      return;
    }
    _agregar(
      ItemInstrumento(
        id: nuevoId(),
        texto: '',
        peso: _rubrica ? (n == 0 ? 100 : (100 / (n + 1)).roundToDouble()) : 1,
        descriptores: _rubrica ? List.filled(_x.escala.length, '') : const [],
      ),
    );
  }

  void _quitarItem(int i) => _quitar(
    _x.copiar(items: [..._x.items]..removeAt(i)),
    _rubrica
        ? 'Criterio quitado'
        : _prueba
        ? 'Pregunta quitada'
        : 'Ítem quitado',
  );

  void _moverItem(int i, int paso) {
    final j = i + paso;
    if (j < 0 || j >= _x.items.length) return;
    final l = [..._x.items];
    final t = l[i];
    l[i] = l[j];
    l[j] = t;
    _set(_x.copiar(items: l), refrescar: true);
  }

  /// Cambia los niveles y ajusta los descriptores de la rúbrica.
  void _niveles(List<NivelInstrumento> n) {
    final menos = n.length < _x.escala.length;
    final y = _x.copiar(
      escala: n,
      items: _rubrica
          ? [
              for (final it in _x.items)
                it.copiar(
                  descriptores: [
                    for (var k = 0; k < n.length; k++)
                      k < it.descriptores.length ? it.descriptores[k] : '',
                  ],
                ),
            ]
          : _x.items,
    );
    // Con menos niveles se pierden los descriptores que sobran.
    if (_rubrica && menos) {
      _quitar(y, 'Ahora hay ${n.length} niveles');
    } else {
      _set(y, refrescar: true);
    }
  }

  void _nivel(int k, NivelInstrumento n) =>
      _set(_x.copiar(escala: [..._x.escala]..[k] = n));

  void _quitarNivel(int k) {
    if (_x.escala.length <= 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hacen falta al menos 2 niveles')),
      );
      return;
    }
    _quitar(
      _x.copiar(
        escala: [..._x.escala]..removeAt(k),
        items: _rubrica
            ? [
                for (final it in _x.items)
                  it.copiar(
                    descriptores: [
                      for (var j = 0; j < it.descriptores.length; j++)
                        if (j != k) it.descriptores[j],
                    ],
                  ),
              ]
            : _x.items,
      ),
      'Nivel quitado',
    );
  }

  void _agregarNivel() {
    final e = _x.escala;
    if (_rubrica) {
      // Las columnas de la rúbrica van de menor a mayor: el nuevo es el mejor.
      final p = e.isEmpty ? 1.0 : _x.puntosMax + 1;
      _niveles([...e, NivelInstrumento('Nivel ${e.length + 1}', p)]);
    } else {
      // En la escala el mejor va arriba: el nuevo es el más bajo.
      final p = e.isEmpty ? 0.0 : (_x.puntosMin - 1).clamp(0, 999).toDouble();
      _niveles([...e, NivelInstrumento('Nivel ${e.length + 1}', p)]);
    }
  }

  void _guardar() {
    final limpio = _x.copiar(
      nombre: _x.nombre.trim(),
      descripcion: _x.descripcion.trim(),
      area: _x.area.trim(),
      items: [
        for (final it in _x.items)
          it.copiar(
            texto: it.texto.trim(),
            descriptores: [for (final d in it.descriptores) d.trim()],
          ),
      ],
      escala: [
        for (final n in _x.escala) NivelInstrumento(n.nombre.trim(), n.puntos),
      ],
    );
    final err = limpio.validar();
    if (err.isNotEmpty) {
      setState(() => _errores = err);
      // La lista de lo que falta está arriba: que se vea.
      if (_scroll.hasClients) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    setState(() => _saliendo = true);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Navigator.pop(context, limpio),
    );
  }

  Future<void> _salir() async {
    if (await confirmar(
      context,
      '¿Salir sin guardar?',
      'Se perderán los cambios que hiciste.',
      accion: 'Salir',
    )) {
      setState(() => _saliendo = true);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => Navigator.pop(context),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tipo = _x.tipo.nombre.toLowerCase();
    return PopScope<Instrumento>(
      canPop: !_cambios || _saliendo,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _salir();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.nuevo
                ? '${_prueba ? 'Nuevo' : 'Nueva'} $tipo'
                : 'Editar $tipo',
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                onPressed: _guardar,
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: _rubrica ? 1200 : 760),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              children: [
                if (_errores.isNotEmpty) _Errores(_errores),
                _Seccion(
                  icono: KipuIcono.ficha,
                  color: const Color(0xFF2F7BFF),
                  titulo: 'Datos',
                  child: _Datos(x: _x, v: _v, onCambio: _set),
                ),
                if (!_rubrica && !_prueba)
                  _Seccion(
                    icono: KipuIcono.ajustes,
                    color: const Color(0xFF14AEEF),
                    titulo: 'Opciones',
                    child: _TipoLista(x: _x, onCambio: _set),
                  ),
                if (_cotejo)
                  _Seccion(
                    icono: KipuIcono.check,
                    color: const Color(0xFF12C27E),
                    titulo: 'Etiquetas',
                    child: _Etiquetas(
                      x: _x,
                      v: _v,
                      onPreset: _niveles,
                      onNivel: _nivel,
                    ),
                  )
                else if (!_rubrica && !_prueba)
                  _Seccion(
                    icono: KipuIcono.reportes,
                    color: const Color(0xFFF5B400),
                    titulo: 'Niveles de la escala',
                    detalle: '${_x.escala.length} · el mejor arriba',
                    child: _NivelesEscala(
                      x: _x,
                      v: _v,
                      onPreset: _niveles,
                      onNivel: _nivel,
                      onQuitar: _quitarNivel,
                      onAgregar: _agregarNivel,
                    ),
                  ),
                if (_prueba)
                  _Seccion(
                    icono: KipuIcono.apuntes,
                    color: const Color(0xFF8B5CF6),
                    titulo: 'Preguntas',
                    detalle:
                        '${_x.items.length} · ${numeroCorto(_x.puntajeTotal)} puntos',
                    child: _Preguntas(
                      x: _x,
                      v: _v,
                      onCambio: _set,
                      onItem: _item,
                      onQuitar: _quitarItem,
                      onMover: _moverItem,
                      onDuplicar: _duplicarItem,
                      nuevo: _nuevo,
                      onAgregar: _agregarItem,
                    ),
                  )
                else if (_rubrica)
                  _Seccion(
                    icono: KipuIcono.rubrica,
                    color: const Color(0xFF8B5CF6),
                    titulo: 'Criterios y niveles',
                    detalle: '${_x.items.length} × ${_x.escala.length}',
                    child: _TablaRubrica(
                      x: _x,
                      v: _v,
                      onCambio: _set,
                      onItem: _item,
                      onQuitarItem: _quitarItem,
                      onMoverItem: _moverItem,
                      onDuplicarItem: _duplicarItem,
                      nuevo: _nuevo,
                      onAgregarItem: _agregarItem,
                      onPreset: _niveles,
                      onNivel: _nivel,
                      onQuitarNivel: _quitarNivel,
                      onAgregarNivel: _agregarNivel,
                    ),
                  )
                else
                  _Seccion(
                    icono: KipuIcono.apuntes,
                    color: const Color(0xFF8B5CF6),
                    titulo: 'Ítems',
                    detalle: '${_x.items.length}',
                    child: _Items(
                      x: _x,
                      v: _v,
                      onItem: _item,
                      onQuitar: _quitarItem,
                      onMover: _moverItem,
                      onDuplicar: _duplicarItem,
                      nuevo: _nuevo,
                      onAgregar: _agregarItem,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                  child: Text(switch (_x.tipo) {
                    TipoInstrumento.cotejo =>
                      'Nota de la celda = ítems logrados ÷ ítems aplicables × '
                          'escala de la columna. ${_x.noObservado ? '«No observado» no cuenta. ' : ''}'
                          '${_x.ponderada ? 'Cada ítem vale sus puntos.' : ''}',
                    TipoInstrumento.escala =>
                      'Nota de la celda = puntos obtenidos ÷ puntos posibles × '
                          'escala de la columna.',
                    TipoInstrumento.rubrica =>
                      'Con AD/A/B/C y 4 niveles, la nota es el nivel promedio. '
                          'Con nota numérica: puntos obtenidos ÷ máximo × nota máxima.',
                    TipoInstrumento.prueba =>
                      'Al evaluar marcas lo que respondió cada estudiante y Kipu '
                          'corrige con la clave. Puntaje ÷ total × escala de la '
                          'columna (0–20 o AD/A/B/C con la conversión).',
                  }, style: const TextStyle(fontSize: 12.5, color: KipuColores.gris)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Errores extends StatelessWidget {
  final List<String> errores;
  const _Errores(this.errores);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFFCE8EB),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Falta completar:',
          style: TextStyle(fontWeight: FontWeight.w600, color: _rojo),
        ),
        for (final e in errores) Text('• $e'),
      ],
    ),
  );
}

class _Seccion extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String titulo;

  /// Cantidad o resumen, en gris a la derecha.
  final String detalle;
  final Widget child;
  const _Seccion({
    required this.icono,
    required this.color,
    required this.titulo,
    required this.child,
    this.detalle = '',
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Cuadrito(icono, color, tam: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                titulo,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: KipuColores.tinta,
                ),
              ),
            ),
            if (detalle.isNotEmpty)
              Text(
                detalle,
                style: const TextStyle(fontSize: 13, color: KipuColores.gris),
              ),
          ],
        ),
        const SizedBox(height: 14),
        child,
      ],
    ),
  );
}

/// Botón de fondo suave para agregar o ajustar.
class _BotonSuave extends StatelessWidget {
  final KipuIcono icono;
  final String texto;
  final VoidCallback onTap;
  final Color color;
  const _BotonSuave(
    this.icono,
    this.texto,
    this.onTap, {
    this.color = ColorAccion.agregar,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Color.lerp(color, Colors.white, .88),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            KipuIcon(icono, size: 16, color: color),
            const SizedBox(width: 8),
            Text(
              texto,
              style: TextStyle(
                fontSize: 14,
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

/// Menú ⋮ de un ítem, criterio o pregunta.
class _MenuFila extends StatelessWidget {
  final String tooltip;
  final int i;
  final int total;
  final void Function(int, int) onMover;
  final ValueChanged<int> onDuplicar;
  final ValueChanged<int> onQuitar;
  const _MenuFila({
    required this.tooltip,
    required this.i,
    required this.total,
    required this.onMover,
    required this.onDuplicar,
    required this.onQuitar,
  });

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: tooltip,
    icon: const Icon(Icons.more_vert, size: 20, color: KipuColores.gris),
    onSelected: (a) => switch (a) {
      'arriba' => onMover(i, -1),
      'abajo' => onMover(i, 1),
      'duplicar' => onDuplicar(i),
      _ => onQuitar(i),
    },
    itemBuilder: (_) => [
      if (i > 0)
        itemMenu('arriba', KipuIcono.arriba, 'Subir', ColorAccion.subir),
      if (i < total - 1)
        itemMenu('abajo', KipuIcono.abajo, 'Bajar', ColorAccion.mover),
      itemMenu('duplicar', KipuIcono.copiar, 'Duplicar', ColorAccion.copiar),
      itemMenu(
        'quitar',
        KipuIcono.borrar,
        'Quitar',
        ColorAccion.borrar,
        peligro: true,
      ),
    ],
  );
}

class _Datos extends StatelessWidget {
  final Instrumento x;
  final int v;
  final void Function(Instrumento, {bool refrescar}) onCambio;
  const _Datos({required this.x, required this.v, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: ValueKey('nombre-$v'),
          initialValue: x.nombre,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Nombre',
            hintText: 'Ej. Exposición sobre el ciclo del agua',
          ),
          onChanged: (t) => onCambio(x.copiar(nombre: t)),
        ),
        const SizedBox(height: 10),
        TextFormField(
          key: ValueKey('desc-$v'),
          initialValue: x.descripcion,
          textCapitalization: TextCapitalization.sentences,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Descripción o indicaciones (opcional)',
          ),
          onChanged: (t) => onCambio(x.copiar(descripcion: t)),
        ),
        const SizedBox(height: 10),
        TextFormField(
          key: ValueKey('area-$v'),
          initialValue: x.area,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Área o curso (opcional)',
            hintText: 'Ej. Ciencia y Tecnología',
          ),
          onChanged: (t) => onCambio(x.copiar(area: t)),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Para:', style: TextStyle(color: KipuColores.gris)),
            for (final n in nivelesEducativos)
              FilterChip(
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(n),
                selected: x.niveles.contains(n),
                selectedColor: KipuColores.moradoClaro,
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: x.niveles.contains(n) ? KipuColores.morado : _linea,
                ),
                onSelected: (on) => onCambio(
                  x.copiar(
                    niveles: [
                      for (final m in nivelesEducativos)
                        if (m == n ? on : x.niveles.contains(m)) m,
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _Competencias(x: x, onCambio: onCambio),
      ],
    );
  }
}

/// Competencias del CNEB que evalúa el instrumento (opcional). Sirven para
/// filtrar y para el registro por competencias del colegio público.
class _Competencias extends StatelessWidget {
  final Instrumento x;
  final void Function(Instrumento, {bool refrescar}) onCambio;
  const _Competencias({required this.x, required this.onCambio});

  Future<void> _elegir(BuildContext context) async {
    final niveles = x.niveles.isEmpty ? nivelesEducativos : x.niveles;
    final lista = [
      for (final c in competenciasCneb)
        if (c.niveles.any(niveles.contains)) c,
    ];
    final elegidas = {...x.competencias};
    final r = await showDialog<Set<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          String areaDe(Competencia c) =>
              c.areas[niveles.firstWhere(
                c.areas.containsKey,
                orElse: () => c.niveles.first,
              )]!;
          final porArea = <String, List<Competencia>>{};
          for (final c in lista) {
            (porArea[areaDe(c)] ??= []).add(c);
          }
          final areas = porArea.keys.toList()
            ..sort(
              (a, b) => ordenAreas.indexOf(a).compareTo(ordenAreas.indexOf(b)),
            );
          return AlertDialog(
            title: const Text('Competencias que evalúa'),
            contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
            content: SizedBox(
              width: 520,
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final a in areas) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text(
                        a.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11.5,
                          letterSpacing: .5,
                          fontWeight: FontWeight.w600,
                          color: KipuColores.gris,
                        ),
                      ),
                    ),
                    for (final c in porArea[a]!)
                      CheckboxListTile(
                        dense: true,
                        value: elegidas.contains(c.id),
                        title: Text(c.nombre),
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: (on) => setState(() {
                          if (on == true) {
                            elegidas.add(c.id);
                          } else {
                            elegidas.remove(c.id);
                          }
                        }),
                      ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, elegidas),
                child: const Text('Listo'),
              ),
            ],
          );
        },
      ),
    );
    if (r == null) return;
    onCambio(
      x.copiar(
        competencias: [
          for (final c in competenciasCneb)
            if (r.contains(c.id)) c.id,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text('Competencias:', style: TextStyle(color: KipuColores.gris)),
        for (final id in x.competencias)
          InputChip(
            label: Text(competenciaPorId(id)?.corto ?? id),
            backgroundColor: KipuColores.moradoClaro,
            side: BorderSide.none,
            onDeleted: () => onCambio(
              x.copiar(
                competencias: [
                  for (final c in x.competencias)
                    if (c != id) c,
                ],
              ),
            ),
          ),
        ActionChip(
          avatar: const KipuIcon(
            KipuIcono.diana,
            size: 16,
            color: ColorAccion.editar,
          ),
          label: Text(x.competencias.isEmpty ? 'Elegir (opcional)' : 'Cambiar'),
          backgroundColor: Colors.white,
          side: const BorderSide(color: _linea),
          onPressed: () => _elegir(context),
        ),
      ],
    );
  }
}

/// Editor de las preguntas del examen: tipo, puntos y clave.
class _Preguntas extends StatelessWidget {
  final Instrumento x;
  final int v;
  final void Function(Instrumento, {bool refrescar}) onCambio;
  final void Function(int, ItemInstrumento) onItem;
  final ValueChanged<int> onQuitar;
  final void Function(int, int) onMover;
  final ValueChanged<int> onDuplicar;
  final VoidCallback onAgregar;

  /// Id de lo recién agregado: su campo toma el cursor.
  final String? nuevo;
  const _Preguntas({
    required this.x,
    required this.v,
    required this.onCambio,
    required this.onItem,
    required this.onQuitar,
    required this.onMover,
    required this.onDuplicar,
    required this.onAgregar,
    required this.nuevo,
  });

  static const _tipos = {
    3: 'A–C',
    4: 'A–D',
    5: 'A–E',
    2: 'V / F',
    0: 'Desarrollo',
  };

  void _agregarVarias(int cuantas) {
    final peso = x.items.lastOrNull?.peso ?? 2;
    onCambio(
      x.copiar(
        items: [
          ...x.items,
          for (var k = 0; k < cuantas; k++)
            ItemInstrumento(id: nuevoId(), texto: '', peso: peso, opciones: 4),
        ],
      ),
      refrescar: true,
    );
  }

  /// Reparte los puntos en proporción para que el total sea 20.
  void _ajustarA20() {
    final p = repartir([for (final it in x.items) it.peso], 20, .5);
    onCambio(
      x.copiar(
        items: [for (final (i, it) in x.items.indexed) it.copiar(peso: p[i])],
      ),
      refrescar: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = x.puntajeTotal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < x.items.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            decoration: BoxDecoration(
              border: Border.all(color: _linea),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 30,
                      child: Text(
                        '${i + 1}.',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('pq-${x.items[i].id}-$v'),
                        autofocus: x.items[i].id == nuevo,
                        initialValue: x.items[i].texto,
                        minLines: 1,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: 'Enunciado (opcional)',
                        ),
                        onChanged: (t) =>
                            onItem(i, x.items[i].copiar(texto: t)),
                      ),
                    ),
                    _MenuFila(
                      tooltip: 'Opciones de la pregunta',
                      i: i,
                      total: x.items.length,
                      onMover: onMover,
                      onDuplicar: onDuplicar,
                      onQuitar: onQuitar,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DropdownButton<int>(
                      value: _tipos.containsKey(x.items[i].opciones)
                          ? x.items[i].opciones
                          : 4,
                      underline: const SizedBox(),
                      borderRadius: BorderRadius.circular(12),
                      items: [
                        for (final e in _tipos.entries)
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                      ],
                      onChanged: (o) {
                        if (o == null) return;
                        final it = x.items[i];
                        onItem(
                          i,
                          it.copiar(
                            opciones: o,
                            sinClave:
                                it.clave == null || it.clave! >= o || o == 0,
                          ),
                        );
                      },
                    ),
                    _CampoPuntos(
                      campo: ValueKey('pp-${x.items[i].id}-$v'),
                      valor: x.items[i].peso,
                      onCambio: (p) => onItem(i, x.items[i].copiar(peso: p)),
                    ),
                    if (!x.items[i].desarrollo)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Clave:',
                            style: TextStyle(color: KipuColores.gris),
                          ),
                          for (final (k, l) in x.items[i].letras.indexed)
                            ChoiceChip(
                              label: Text(l),
                              selected: x.items[i].clave == k,
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              selectedColor: KipuColores.morado,
                              labelStyle: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: x.items[i].clave == k
                                    ? Colors.white
                                    : KipuColores.tinta,
                              ),
                              onSelected: (_) =>
                                  onItem(i, x.items[i].copiar(clave: k)),
                            ),
                        ],
                      )
                    else
                      const Text(
                        'Se corrige a mano',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: KipuColores.gris,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                'Total: ${numeroCorto(total)} puntos',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if ((total - 20).abs() >= .01 && total > 0)
              _BotonSuave(
                KipuIcono.calculadora,
                'Ajustar a 20',
                _ajustarA20,
                color: ColorAccion.mover,
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _BotonSuave(KipuIcono.agregar, 'Pregunta', onAgregar),
            _BotonSuave(
              KipuIcono.agregar,
              '5 de opción múltiple',
              () => _agregarVarias(5),
              color: ColorAccion.copiar,
            ),
          ],
        ),
      ],
    );
  }
}

/// Opción que se prende o se apaga; se pueden combinar.
class _Opcion extends StatelessWidget {
  final String titulo;
  final String detalle;
  final bool activo;
  final ValueChanged<bool> onCambio;
  const _Opcion({
    required this.titulo,
    required this.detalle,
    required this.activo,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => onCambio(!activo),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  detalle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: KipuColores.gris,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(value: activo, onChanged: onCambio),
        ],
      ),
    ),
  );
}

class _TipoLista extends StatelessWidget {
  final Instrumento x;
  final void Function(Instrumento, {bool refrescar}) onCambio;
  const _TipoLista({required this.x, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    final cotejo = x.tipo == TipoInstrumento.cotejo;
    return Column(
      children: [
        _Opcion(
          titulo: 'Opción «No observado»',
          detalle:
              'Lo que no llegaste a ver no cuenta en la nota. Útil en Inicial '
              'y en la observación del día a día.',
          activo: x.noObservado,
          onCambio: (on) => onCambio(x.copiar(noObservado: on)),
        ),
        const Divider(height: 12, color: _linea),
        _Opcion(
          titulo: cotejo ? 'Puntos por ítem' : 'Peso por ítem',
          detalle: cotejo
              ? 'Cada ítem tiene sus puntos. Apagado, todos valen igual.'
              : 'Los ítems importantes cuentan más. Apagado, todos valen igual.',
          activo: x.ponderada,
          onCambio: (on) => onCambio(x.copiar(ponderada: on)),
        ),
      ],
    );
  }
}

Widget _presets(
  List<PresetNiveles> presets,
  List<NivelInstrumento> actual,
  ValueChanged<List<NivelInstrumento>> onPreset,
) {
  bool igual(List<NivelInstrumento> a) =>
      a.length == actual.length &&
      [
        for (var i = 0; i < a.length; i++)
          a[i].nombre == actual[i].nombre && a[i].puntos == actual[i].puntos,
      ].every((b) => b);
  return Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final p in presets)
        ChoiceChip(
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          label: Text(p.nombre),
          selected: igual(p.niveles),
          showCheckmark: false,
          selectedColor: KipuColores.moradoClaro,
          backgroundColor: KipuColores.fondo,
          side: BorderSide.none,
          onSelected: (_) => onPreset(p.niveles),
        ),
    ],
  );
}

class _Etiquetas extends StatelessWidget {
  final Instrumento x;
  final int v;
  final ValueChanged<List<NivelInstrumento>> onPreset;
  final void Function(int, NivelInstrumento) onNivel;
  const _Etiquetas({
    required this.x,
    required this.v,
    required this.onPreset,
    required this.onNivel,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _presets(etiquetasCotejo, x.escala, onPreset),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var k = 0; k < x.escala.length && k < 2; k++) ...[
              if (k > 0) const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  key: ValueKey('et-$k-$v'),
                  initialValue: x.escala[k].nombre,
                  decoration: InputDecoration(
                    labelText: k == 0 ? 'Positiva' : 'Negativa',
                  ),
                  onChanged: (t) =>
                      onNivel(k, NivelInstrumento(t, x.escala[k].puntos)),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _CampoPuntos extends StatelessWidget {
  final Key campo;
  final double valor;
  final String sufijo;
  final ValueChanged<double> onCambio;
  const _CampoPuntos({
    required this.campo,
    required this.valor,
    required this.onCambio,
    this.sufijo = 'pts',
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 92,
    child: TextFormField(
      key: campo,
      initialValue: numeroCorto(valor),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textAlign: TextAlign.center,
      decoration: InputDecoration(
        isDense: true,
        suffixText: sufijo,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      ),
      onChanged: (t) {
        final n = _leerNumero(t);
        if (n != null && n >= 0) onCambio(n);
      },
    ),
  );
}

class _NivelesEscala extends StatelessWidget {
  final Instrumento x;
  final int v;
  final ValueChanged<List<NivelInstrumento>> onPreset;
  final void Function(int, NivelInstrumento) onNivel;
  final ValueChanged<int> onQuitar;
  final VoidCallback onAgregar;
  const _NivelesEscala({
    required this.x,
    required this.v,
    required this.onPreset,
    required this.onNivel,
    required this.onQuitar,
    required this.onAgregar,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _presets(nivelesEscala, x.escala, onPreset),
        const SizedBox(height: 12),
        for (var k = 0; k < x.escala.length; k++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey('niv-$k-$v'),
                    initialValue: x.escala[k].nombre,
                    decoration: const InputDecoration(isDense: true),
                    onChanged: (t) =>
                        onNivel(k, NivelInstrumento(t, x.escala[k].puntos)),
                  ),
                ),
                const SizedBox(width: 8),
                _CampoPuntos(
                  campo: ValueKey('nivp-$k-$v'),
                  valor: x.escala[k].puntos,
                  onCambio: (p) =>
                      onNivel(k, NivelInstrumento(x.escala[k].nombre, p)),
                ),
                IconButton(
                  tooltip: 'Quitar nivel',
                  onPressed: () => onQuitar(k),
                  icon: const KipuIcon(
                    KipuIcono.borrar,
                    size: 20,
                    color: KipuColores.gris,
                  ),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: _BotonSuave(KipuIcono.agregar, 'Nivel', onAgregar),
        ),
      ],
    );
  }
}

class _Items extends StatelessWidget {
  final Instrumento x;
  final int v;
  final void Function(int, ItemInstrumento) onItem;
  final ValueChanged<int> onQuitar;
  final void Function(int, int) onMover;
  final ValueChanged<int> onDuplicar;
  final VoidCallback onAgregar;

  /// Id de lo recién agregado: su campo toma el cursor.
  final String? nuevo;
  const _Items({
    required this.x,
    required this.v,
    required this.onItem,
    required this.onQuitar,
    required this.onMover,
    required this.onDuplicar,
    required this.onAgregar,
    required this.nuevo,
  });

  @override
  Widget build(BuildContext context) {
    final total = x.items.fold<double>(0, (s, i) => s + i.peso);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < x.items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    '${i + 1}.',
                    style: const TextStyle(color: KipuColores.gris),
                  ),
                ),
                Expanded(
                  child: TextFormField(
                    key: ValueKey('it-${x.items[i].id}-$v'),
                    autofocus: x.items[i].id == nuevo,
                    initialValue: x.items[i].texto,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 1,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Lo que debe hacer o mostrar el estudiante',
                      hintMaxLines: 1,
                    ),
                    onChanged: (t) => onItem(i, x.items[i].copiar(texto: t)),
                  ),
                ),
                if (x.ponderada) ...[
                  const SizedBox(width: 8),
                  _CampoPuntos(
                    campo: ValueKey('itp-${x.items[i].id}-$v'),
                    valor: x.items[i].peso,
                    sufijo: x.tipo == TipoInstrumento.cotejo ? 'pts' : 'peso',
                    onCambio: (p) => onItem(i, x.items[i].copiar(peso: p)),
                  ),
                ],
                _MenuFila(
                  tooltip: 'Opciones del ítem',
                  i: i,
                  total: x.items.length,
                  onMover: onMover,
                  onDuplicar: onDuplicar,
                  onQuitar: onQuitar,
                ),
              ],
            ),
          ),
        if (x.ponderada && x.items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 24),
            child: Text(
              'Total: ${numeroCorto(total)} ${x.tipo == TipoInstrumento.cotejo ? 'puntos' : ''}',
              style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: _BotonSuave(KipuIcono.agregar, 'Ítem', onAgregar),
        ),
      ],
    );
  }
}

class _TablaRubrica extends StatelessWidget {
  final Instrumento x;
  final int v;
  final void Function(Instrumento, {bool refrescar}) onCambio;
  final void Function(int, ItemInstrumento) onItem;
  final ValueChanged<int> onQuitarItem;
  final void Function(int, int) onMoverItem;
  final ValueChanged<int> onDuplicarItem;
  final String? nuevo;
  final VoidCallback onAgregarItem;
  final ValueChanged<List<NivelInstrumento>> onPreset;
  final void Function(int, NivelInstrumento) onNivel;
  final ValueChanged<int> onQuitarNivel;
  final VoidCallback onAgregarNivel;
  const _TablaRubrica({
    required this.x,
    required this.v,
    required this.onCambio,
    required this.onItem,
    required this.onQuitarItem,
    required this.onMoverItem,
    required this.onDuplicarItem,
    required this.nuevo,
    required this.onAgregarItem,
    required this.onPreset,
    required this.onNivel,
    required this.onQuitarNivel,
    required this.onAgregarNivel,
  });

  static const _anchoCriterio = 170.0;
  static const _minNivel = 170.0;

  Future<void> _editarDescriptor(BuildContext context, int i, int k) async {
    final it = x.items[i];
    final c = TextEditingController(
      text: k < it.descriptores.length ? it.descriptores[k] : '',
    );
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '${it.texto.isEmpty ? 'Criterio ${i + 1}' : it.texto} · ${x.escala[k].nombre}',
        ),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: c,
            autofocus: true,
            minLines: 4,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Qué hace el estudiante en este nivel',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
    if (r == null) return;
    final d = [
      for (var j = 0; j < x.escala.length; j++)
        j == k ? r : (j < it.descriptores.length ? it.descriptores[j] : ''),
    ];
    onItem(i, it.copiar(descriptores: d));
  }

  @override
  Widget build(BuildContext context) {
    final suma = x.items.fold<double>(0, (s, i) => s + i.peso);
    final auto = !x.ponderada;
    final descuadre = !auto && x.items.isNotEmpty && (suma - 100).abs() > .01;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Porcentajes automáticos',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Switch(
              value: auto,
              onChanged: (on) {
                if (on) {
                  onCambio(x.copiar(ponderada: false));
                } else {
                  // Al pasar a manual, repartimos 100 % para empezar.
                  final partes = repartir(
                    List.filled(x.items.length, 1),
                    100,
                    1,
                  );
                  onCambio(
                    x.copiar(
                      ponderada: true,
                      items: [
                        for (final it in x.items)
                          it.copiar(peso: partes[x.items.indexOf(it)]),
                      ],
                    ),
                    refrescar: true,
                  );
                }
              },
            ),
          ],
        ),
        Text(
          auto
              ? 'Todos los criterios valen lo mismo.'
              : 'Escribe el % de cada criterio. Suman ${numeroCorto(suma)} %.',
          style: TextStyle(
            fontSize: 12.5,
            color: descuadre ? _rojo : KipuColores.gris,
          ),
        ),
        if (descuadre) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: _BotonSuave(KipuIcono.calculadora, 'Ajustar a 100 %', () {
              final p = repartir([for (final it in x.items) it.peso], 100, 1);
              onCambio(
                x.copiar(
                  items: [
                    for (final (i, it) in x.items.indexed)
                      it.copiar(peso: p[i]),
                  ],
                ),
                refrescar: true,
              );
            }, color: ColorAccion.mover),
          ),
        ],
        const SizedBox(height: 12),
        _presets(nivelesRubrica, x.escala, onPreset),
        const SizedBox(height: 6),
        const Text(
          'Toca un descriptor para escribirlo. Los niveles van de menor a mayor logro.',
          style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) => c.maxWidth < 620
              ? _enLista(context, auto)
              : _enTabla(context, auto, c.maxWidth),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _BotonSuave(KipuIcono.agregar, 'Criterio', onAgregarItem),
            _BotonSuave(
              KipuIcono.agregar,
              'Nivel',
              onAgregarNivel,
              color: ColorAccion.copiar,
            ),
          ],
        ),
      ],
    );
  }

  String _descriptor(int i, int k) {
    final d = x.items[i].descriptores;
    return k < d.length ? d[k] : '';
  }

  Widget _nombreNivel(int k) => TextFormField(
    key: ValueKey('rn-$k-$v'),
    initialValue: x.escala[k].nombre,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontWeight: FontWeight.w700,
      color: colorNivel(k, x.escala.length),
    ),
    decoration: const InputDecoration(
      isDense: true,
      filled: false,
      hintText: 'Nivel',
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
    ),
    onChanged: (t) => onNivel(k, NivelInstrumento(t, x.escala[k].puntos)),
  );

  Widget _puntosNivel(int k) => _CampoPuntos(
    campo: ValueKey('rp-$k-$v'),
    valor: x.escala[k].puntos,
    onCambio: (p) => onNivel(k, NivelInstrumento(x.escala[k].nombre, p)),
  );

  Widget _quitarNivelBoton(int k) => IconButton(
    tooltip: 'Quitar nivel',
    visualDensity: VisualDensity.compact,
    onPressed: () => onQuitarNivel(k),
    icon: const KipuIcon(KipuIcono.borrar, size: 18, color: KipuColores.gris),
  );

  /// Nombre del criterio, su menú y su porcentaje.
  Widget _criterio(int i, bool auto) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: TextFormField(
              key: ValueKey('rc-${x.items[i].id}-$v'),
              autofocus: x.items[i].id == nuevo,
              initialValue: x.items[i].texto,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                isDense: true,
                filled: false,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
                hintText: 'Criterio',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
              ),
              onChanged: (t) => onItem(i, x.items[i].copiar(texto: t)),
            ),
          ),
          _MenuFila(
            tooltip: 'Opciones del criterio',
            i: i,
            total: x.items.length,
            onMover: onMoverItem,
            onDuplicar: onDuplicarItem,
            onQuitar: onQuitarItem,
          ),
        ],
      ),
      if (!auto)
        Align(
          alignment: Alignment.centerLeft,
          child: _CampoPuntos(
            campo: ValueKey('rw-${x.items[i].id}-$v'),
            valor: x.items[i].peso,
            sufijo: '%',
            onCambio: (p) => onItem(i, x.items[i].copiar(peso: p)),
          ),
        ),
    ],
  );

  Widget _textoDescriptor(int i, int k) {
    final d = _descriptor(i, k);
    return Text(
      d.isEmpty ? 'Toca para escribir…' : d,
      style: TextStyle(
        fontSize: 13,
        color: d.isEmpty ? KipuColores.gris : KipuColores.tinta,
      ),
    );
  }

  /// En el celular: los niveles en lista y cada criterio en su tarjeta, sin
  /// tener que mover una tabla de lado.
  Widget _enLista(BuildContext context, bool auto) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var k = 0; k < x.escala.length; k++)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.fromLTRB(8, 4, 0, 4),
          decoration: BoxDecoration(
            color: colorNivel(k, x.escala.length).withValues(alpha: .1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(child: _nombreNivel(k)),
              _puntosNivel(k),
              _quitarNivelBoton(k),
            ],
          ),
        ),
      const SizedBox(height: 6),
      for (var i = 0; i < x.items.length; i++)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(10, 4, 0, 6),
          decoration: BoxDecoration(
            border: Border.all(color: _linea),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _criterio(i, auto),
              for (var k = 0; k < x.escala.length; k++)
                InkWell(
                  onTap: () => _editarDescriptor(context, i, k),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 9, 10, 9),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 88,
                          child: Text(
                            x.escala[k].nombre,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colorNivel(k, x.escala.length),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: _textoDescriptor(i, k)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
    ],
  );

  /// En PC: la tabla ocupa todo el ancho; si hay muchos niveles, se desliza.
  Widget _enTabla(BuildContext context, bool auto, double ancho) {
    final n = x.escala.length;
    final nivel = math.max(_minNivel, (ancho - _anchoCriterio) / n - 8);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: _anchoCriterio),
              for (var k = 0; k < n; k++)
                Container(
                  width: nivel,
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.fromLTRB(8, 6, 2, 8),
                  decoration: BoxDecoration(
                    color: colorNivel(k, n).withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: _nombreNivel(k)),
                          _quitarNivelBoton(k),
                        ],
                      ),
                      _puntosNivel(k),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < x.items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: _anchoCriterio,
                      padding: const EdgeInsets.fromLTRB(8, 4, 0, 8),
                      decoration: BoxDecoration(
                        border: Border.all(color: _linea),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: _criterio(i, auto),
                    ),
                    for (var k = 0; k < n; k++)
                      Container(
                        width: nivel,
                        constraints: const BoxConstraints(minHeight: 90),
                        margin: const EdgeInsets.only(left: 8),
                        child: Material(
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: _linea),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _editarDescriptor(context, i, k),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: _textoDescriptor(i, k),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ═════════════════════════════ EVALUAR ═════════════════════════════

/// Abre el instrumento de una columna para evaluar estudiante por estudiante.
Future<void> evaluarConInstrumento(
  BuildContext context, {
  required RegistroColumna columna,
  required Instrumento instrumento,
  required Escala escala,
  required List<Estudiante> estudiantes,
  required int inicio,
  required Map<int, int> equipos,
  required Color color,
  int decimales = 0,
  Redondeo redondeo = Redondeo.normal,
}) => Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => EvaluarInstrumento(
      columna: columna,
      instrumento: instrumento,
      escala: escala,
      estudiantes: estudiantes,
      inicio: inicio,
      equipos: equipos,
      color: color,
      decimales: decimales,
      redondeo: redondeo,
    ),
  ),
);

class EvaluarInstrumento extends StatefulWidget {
  final RegistroColumna columna;
  final Instrumento instrumento;
  final Escala escala;
  final List<Estudiante> estudiantes;
  final int inicio;
  final Map<int, int> equipos;
  final Color color;
  final int decimales;
  final Redondeo redondeo;

  const EvaluarInstrumento({
    this.decimales = 0,
    this.redondeo = Redondeo.normal,
    super.key,
    required this.columna,
    required this.instrumento,
    required this.escala,
    required this.estudiantes,
    required this.inicio,
    required this.equipos,
    required this.color,
  });

  @override
  State<EvaluarInstrumento> createState() => _EvaluarInstrumentoState();
}

class _EvaluarInstrumentoState extends State<EvaluarInstrumento> {
  late int _i = widget.inicio.clamp(0, widget.estudiantes.length - 1).toInt();
  Map<int, Marcas>? _todas;
  List<double>? _tramos;
  Map<String, int> _m = {};
  final _comentario = TextEditingController();
  bool _guardando = false;
  final _scroll = ScrollController();

  Instrumento get _ins => widget.instrumento;
  Estudiante get _e => widget.estudiantes[_i];
  bool get _equipo => widget.columna.enEquipo && widget.equipos[_e.id] != null;
  List<Estudiante> get _integrantes => _equipo
      ? widget.estudiantes
            .where((x) => widget.equipos[x.id] == widget.equipos[_e.id])
            .toList()
      : [_e];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final m = await db.leerMarcas(widget.columna.id);
    final t = widget.escala.numerica
        ? null
        : await db.leerTramos(widget.escala);
    if (!mounted) return;
    setState(() {
      _todas = m;
      _tramos = t;
      _abrir();
    });
  }

  void _abrir() {
    final m = _todas?[_e.id] ?? const Marcas();
    _m = {...m.porItem};
    _comentario.text = m.comentario;
  }

  @override
  void dispose() {
    _comentario.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Resultado? get _resultado => calcular(_ins, Marcas(_m));

  String? get _valor {
    final r = _resultado;
    return r == null
        ? null
        : valorEnEscala(
            _ins,
            r,
            widget.escala,
            tramos: _tramos,
            decimales: widget.decimales,
            redondeo: widget.redondeo,
          );
  }

  Marcas get _guardadas => _todas?[_e.id] ?? const Marcas();

  /// Hay algo marcado o escrito que todavía no se guardó.
  bool get _cambios =>
      _todas != null &&
      (!mapEquals(_m, _guardadas.porItem) ||
          _comentario.text.trim() != _guardadas.comentario.trim());

  /// Borra lo marcado y la nota de este estudiante (o de su equipo).
  Future<void> _borrar() async {
    if (_guardadas.vacia) {
      // No se guardó nada todavía: solo se limpia la pantalla.
      setState(_abrir);
      return;
    }
    final n = _integrantes.length;
    if (!await confirmar(
      context,
      '¿Borrar esta evaluación?',
      n > 1
          ? 'Se borran lo marcado y la nota de los $n integrantes del equipo.'
          : 'Se borran lo marcado y la nota de ${_e.nombres}.',
      accion: 'Borrar',
    )) {
      return;
    }
    await _guardar(borrar: true, paso: 0);
    if (mounted) setState(_abrir);
  }

  /// Al salir con algo sin guardar, pregunta qué hacer.
  Future<void> _salir() async {
    final guardar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Guardar antes de salir?'),
        content: Text('Lo que marcaste a ${_e.nombres} todavía no se guardó.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Salir sin guardar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar y salir'),
          ),
        ],
      ),
    );
    if (guardar == null || !mounted) return;
    if (guardar) await _guardar(paso: 0);
    if (mounted) Navigator.pop(context);
  }

  /// Guarda y pasa al estudiante de al lado ([paso] 0 = se queda aquí).
  Future<void> _guardar({bool borrar = false, int paso = 1}) async {
    if (_guardando) return;
    // Sin cambios no se toca nada: así no se borra una nota puesta a mano.
    if (!borrar && !_cambios) {
      if (paso != 0) _mover(paso);
      return;
    }
    setState(() => _guardando = true);
    final marcas = borrar ? null : Marcas({..._m}, _comentario.text);
    final valor = borrar ? null : _valor;
    final ids = [for (final x in _integrantes) x.id];
    await db.guardarMarcas(widget.columna.id, ids, marcas);
    for (final id in ids) {
      // Solo un comentario, sin nada marcado, no borra la nota que había.
      final antes = calcular(_ins, _todas?[id] ?? const Marcas());
      if (borrar || valor != null || antes != null) {
        await db.ponerNota(widget.columna.id, id, valor);
      }
      if (marcas == null || marcas.vacia) {
        _todas?.remove(id);
      } else {
        _todas?[id] = marcas;
      }
    }
    if (!mounted) return;
    setState(() => _guardando = false);
    if (paso != 0) _mover(paso);
  }

  void _mover(int paso) {
    var j = _i + paso;
    final eq = _equipo ? widget.equipos[_e.id] : null;
    while (eq != null &&
        j >= 0 &&
        j < widget.estudiantes.length &&
        widget.equipos[widget.estudiantes[j].id] == eq) {
      j += paso;
    }
    if (j < 0) return;
    if (j >= widget.estudiantes.length) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _i = j;
      _abrir();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _marcar(String item, int k) => setState(() {
    if (_m[item] == k) {
      _m.remove(item);
    } else {
      _m[item] = k;
    }
  });

  /// El nivel con más puntos, esté en el orden que esté.
  int get _mejorNivel =>
      _ins.escala.indexWhere((n) => n.puntos == _ins.puntosMax);

  /// Marca todos los ítems sin marcar con el mejor nivel: lo más rápido
  /// cuando casi todo está bien y solo hay que corregir un par.
  void _todoMejor() => setState(() {
    final mejor = _mejorNivel;
    for (final it in _ins.items) {
      _m.putIfAbsent(it.id, () => mejor);
    }
  });

  @override
  Widget build(BuildContext context) {
    final cargando = _todas == null;
    final base = widget.color;
    final r = _resultado;
    final valor = _valor;
    final total = widget.estudiantes.length;
    final prueba = _ins.tipo == TipoInstrumento.prueba;
    final mejor = prueba || _ins.escala.isEmpty
        ? ''
        : _ins.escala[_mejorNivel].nombre;
    final faltan = _ins.items.where((it) => !_m.containsKey(it.id)).length;
    final algo =
        _m.isNotEmpty || _comentario.text.isNotEmpty || !_guardadas.vacia;
    return PopScope(
      canPop: !_cambios,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _salir();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${tituloNombre(_e.apellidos)}, ${_e.nombres}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${_i + 1} de $total · ${widget.columna.codigo} · ${_ins.nombre}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
              ),
            ],
          ),
        ),
        body: cargando
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      _ResultadoVivo(
                        valor: valor,
                        escala: widget.escala,
                        detalle: r == null
                            ? (prueba
                                  ? 'Marca lo que respondió en cada pregunta'
                                  : 'Marca los ítems para calcular la nota')
                            : describirResultado(_ins, r),
                        color: base,
                        equipo: _equipo
                            ? 'Equipo ${widget.equipos[_e.id]} · se guarda para '
                                  '${_integrantes.length} integrantes'
                            : null,
                      ),
                      const SizedBox(height: 8),
                      if (prueba)
                        _RespuestasRapidas(
                          key: ValueKey('rr-${_e.id}'),
                          onAplicar: (t) => setState(
                            () => _m = respuestasRapidas(_ins, t, _m),
                          ),
                        )
                      else if (faltan > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _BotonSuave(
                              KipuIcono.check,
                              'Marcar lo que falta como «$mejor»',
                              _todoMejor,
                            ),
                          ),
                        ),
                      if (_ins.tipo == TipoInstrumento.rubrica)
                        _RubricaCuadro(
                          ins: _ins,
                          marcas: _m,
                          color: base,
                          onMarca: _marcar,
                        )
                      else
                        for (final (n, it) in _ins.items.indexed)
                          prueba
                              ? _PreguntaEvaluar(
                                  n: n,
                                  item: it,
                                  marca: _m[it.id],
                                  color: base,
                                  onMarca: (k) => _marcar(it.id, k),
                                )
                              : _ItemEvaluar(
                                  n: n,
                                  item: it,
                                  ins: _ins,
                                  marca: _m[it.id],
                                  color: base,
                                  onMarca: (k) => _marcar(it.id, k),
                                ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _comentario,
                        onChanged: (_) => setState(() {}),
                        minLines: 2,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Comentario (opcional)',
                          hintText:
                              'Lo que observaste. Te servirá para la conclusión '
                              'descriptiva.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: _linea)),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Anterior',
                  onPressed: _i > 0 && !cargando && !_guardando
                      ? () => _guardar(paso: -1)
                      : null,
                  icon: KipuIcon(KipuIcono.izquierda, color: KipuColores.tinta),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: _rojo),
                  onPressed: cargando || _guardando || !algo ? null : _borrar,
                  child: const Text('Borrar'),
                ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: base),
                  onPressed: cargando || _guardando ? null : _guardar,
                  child: Text(
                    _cambios
                        ? (_i + 1 >= total
                              ? 'Guardar y terminar'
                              : 'Guardar y seguir')
                        : (_i + 1 >= total ? 'Terminar' : 'Siguiente'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultadoVivo extends StatelessWidget {
  final String? valor;
  final Escala escala;
  final String detalle;
  final Color color;
  final String? equipo;
  const _ResultadoVivo({
    required this.valor,
    required this.escala,
    required this.detalle,
    required this.color,
    this.equipo,
  });

  @override
  Widget build(BuildContext context) {
    Color tono = color;
    if (valor != null && !escala.numerica) {
      final v = escala.valores.where((x) => x.codigo == valor).firstOrNull;
      if (v != null) tono = Color(v.color);
    } else if (valor != null && escala.aprueba != null) {
      final n = double.tryParse(valor!);
      if (n != null && n < escala.aprueba!) tono = _rojo;
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 64),
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: valor == null
                  ? KipuColores.fondo
                  : tono.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                valor ?? '—',
                style: TextStyle(
                  fontSize: valor != null && valor!.length > 3 ? 16 : 24,
                  fontWeight: FontWeight.w800,
                  color: valor == null ? KipuColores.gris : tono,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nota en la columna (${escala.nombre})',
                  style: const TextStyle(fontSize: 12, color: KipuColores.gris),
                ),
                Text(
                  detalle,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (equipo != null)
                  Text(equipo!, style: TextStyle(fontSize: 12.5, color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemEvaluar extends StatelessWidget {
  final int n;
  final ItemInstrumento item;
  final Instrumento ins;
  final int? marca;
  final Color color;
  final ValueChanged<int> onMarca;
  const _ItemEvaluar({
    required this.n,
    required this.item,
    required this.ins,
    required this.marca,
    required this.color,
    required this.onMarca,
  });

  @override
  Widget build(BuildContext context) {
    Widget opcion(int k, String t, Color c) {
      final on = marca == k;
      return ChoiceChip(
        label: Text(t),
        selected: on,
        showCheckmark: false,
        selectedColor: c,
        backgroundColor: Colors.white,
        side: BorderSide(color: on ? c : _linea),
        labelStyle: TextStyle(
          color: on ? Colors.white : KipuColores.tinta,
          fontWeight: on ? FontWeight.w600 : FontWeight.w400,
        ),
        onSelected: (_) => onMarca(k),
      );
    }

    final niveles = ins.escala.length;
    Color tono(int k) {
      // Del color base (mejor) a rojo (peor).
      if (niveles <= 1) return color;
      return Color.lerp(color, _rojo, k / (niveles - 1))!;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: marca == null ? Colors.white : color.withValues(alpha: .35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${n + 1}. ',
                style: const TextStyle(color: KipuColores.gris),
              ),
              Expanded(
                child: Text(item.texto, style: const TextStyle(fontSize: 15)),
              ),
              if (ins.ponderada)
                Text(
                  '${numeroCorto(item.peso)} pts',
                  style: const TextStyle(fontSize: 12, color: KipuColores.gris),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var k = 0; k < niveles; k++)
                opcion(k, ins.escala[k].nombre, tono(k)),
              if (ins.noObservado)
                opcion(marcaNoObservado, 'No observado', KipuColores.gris),
            ],
          ),
        ],
      ),
    );
  }
}

class _RespuestasRapidas extends StatefulWidget {
  final ValueChanged<String> onAplicar;
  const _RespuestasRapidas({super.key, required this.onAplicar});

  @override
  State<_RespuestasRapidas> createState() => _RespuestasRapidasState();
}

class _RespuestasRapidasState extends State<_RespuestasRapidas> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _aplicar() {
    if (_c.text.trim().isEmpty) return;
    widget.onAplicar(_c.text);
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _c,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              isDense: true,
              labelText: 'Respuestas de corrido (opcional)',
              hintText: 'Ej. BADC VF-A  («-» = no respondió)',
            ),
            onSubmitted: (_) => _aplicar(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.tonal(onPressed: _aplicar, child: const Text('Aplicar')),
      ],
    ),
  );
}

/// Una pregunta del examen: se marca lo que respondió el estudiante y se ve
/// al momento si es correcto. En desarrollo se eligen los puntos.
class _PreguntaEvaluar extends StatelessWidget {
  final int n;
  final ItemInstrumento item;
  final int? marca;
  final Color color;
  final ValueChanged<int> onMarca;
  const _PreguntaEvaluar({
    required this.n,
    required this.item,
    required this.marca,
    required this.color,
    required this.onMarca,
  });

  static const _verde = Color(0xFF0E7A5F);

  @override
  Widget build(BuildContext context) {
    final it = item;
    final respondio = marca != null && marca! >= 0;
    final bien = it.desarrollo
        ? (respondio && marca! / 2 >= it.peso)
        : (respondio && marca == it.clave);
    Widget chip(int k, String t, {Color? c}) {
      final on = marca == k;
      final tono = c ?? color;
      return ChoiceChip(
        label: Text(t),
        selected: on,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        selectedColor: tono,
        backgroundColor: Colors.white,
        side: BorderSide(color: on ? tono : _linea),
        labelStyle: TextStyle(
          color: on ? Colors.white : KipuColores.tinta,
          fontWeight: FontWeight.w600,
        ),
        onSelected: (_) => onMarca(k),
      );
    }

    // Desarrollo: de medio en medio punto si vale 5 o menos; si no, de 1 en 1.
    final paso = it.peso <= 5 ? 1 : 2;
    final maximo = (it.peso * 2).round();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: !respondio && marca == null
              ? Colors.white
              : (bien ? _verde : _rojo).withValues(alpha: .4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${n + 1}. ',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Expanded(
                child: Text(
                  it.texto.isEmpty
                      ? (it.desarrollo ? 'Desarrollo' : 'Pregunta ${n + 1}')
                      : it.texto,
                  style: const TextStyle(fontSize: 14.5),
                ),
              ),
              Text(
                '${numeroCorto(it.peso)} pts',
                style: const TextStyle(fontSize: 12, color: KipuColores.gris),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: it.desarrollo
                ? [
                    for (final k in [
                      for (var j = 0; j < maximo; j += paso) j,
                      maximo,
                    ])
                      chip(k, numeroCorto(k / 2), c: colorNivel(k, maximo + 1)),
                  ]
                : [
                    for (final (k, l) in it.letras.indexed)
                      chip(
                        k,
                        l,
                        c: marca == k ? (k == it.clave ? _verde : _rojo) : null,
                      ),
                    chip(marcaNoObservado, 'En blanco', c: KipuColores.gris),
                    if (respondio && !bien && it.clave != null)
                      Text(
                        'Correcta: ${it.letras[it.clave!]}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: _verde,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
          ),
        ],
      ),
    );
  }
}

/// Rúbrica en un cuadro: criterios × niveles, con los puntos de cada nivel.
/// Se toca la celda y listo. En pantallas angostas las celdas muestran solo
/// el nivel y sus puntos; «Ver descriptores» muestra el texto completo.
class _RubricaCuadro extends StatefulWidget {
  final Instrumento ins;
  final Map<String, int> marcas;
  final Color color;
  final void Function(String, int) onMarca;
  const _RubricaCuadro({
    required this.ins,
    required this.marcas,
    required this.color,
    required this.onMarca,
  });

  @override
  State<_RubricaCuadro> createState() => _RubricaCuadroState();
}

class _RubricaCuadroState extends State<_RubricaCuadro> {
  bool? _descriptores;

  @override
  Widget build(BuildContext context) {
    final ins = widget.ins;
    final n = ins.escala.length;
    final suma = ins.items.fold<double>(0, (s, i) => s + ins.pesoDe(i));
    return LayoutBuilder(
      builder: (context, caja) {
        final ancho = caja.maxWidth >= 640;
        final verTexto = _descriptores ?? ancho;
        final colCriterio = ancho ? 170.0 : 88.0;
        var obtenidos = 0.0, maximo = 0.0;
        for (final it in ins.items) {
          final k = widget.marcas[it.id];
          if (k != null && k >= 0 && k < n) obtenidos += ins.escala[k].puntos;
          maximo += ins.puntosMax;
        }
        final marcados = ins.items
            .where((it) => widget.marcas[it.id] != null)
            .length;

        Widget celda(ItemInstrumento it, int k) {
          final on = widget.marcas[it.id] == k;
          final c = colorNivel(k, n);
          final d = k < it.descriptores.length ? it.descriptores[k] : '';
          return Padding(
            padding: const EdgeInsets.all(2),
            child: Material(
              color: on ? c.withValues(alpha: .16) : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: on ? c : _linea, width: on ? 2 : 1),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => widget.onMarca(it.id, k),
                child: Container(
                  constraints: BoxConstraints(minHeight: verTexto ? 64 : 44),
                  padding: const EdgeInsets.all(6),
                  alignment: verTexto ? Alignment.topLeft : Alignment.center,
                  child: verTexto
                      ? Text(
                          d.isEmpty ? '—' : d,
                          textAlign: TextAlign.justify,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                          ),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              numeroCorto(ins.escala[k].puntos),
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: on ? c : KipuColores.tinta,
                              ),
                            ),
                            if (on)
                              KipuIcon(KipuIcono.check, size: 14, color: c),
                          ],
                        ),
                ),
              ),
            ),
          );
        }

        final tabla = Table(
          columnWidths: {
            0: FixedColumnWidth(colCriterio),
            for (var k = 1; k <= n; k++)
              k: verTexto && !ancho
                  ? const FixedColumnWidth(150)
                  : const FlexColumnWidth(),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.top,
          children: [
            TableRow(
              children: [
                const SizedBox(),
                for (var k = 0; k < n; k++)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: ancho ? 4 : 1,
                      ),
                      decoration: BoxDecoration(
                        color: colorNivel(k, n).withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: [
                          // En el celular el nombre se achica en vez de partirse.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              ancho
                                  ? ins.escala[k].nombre
                                  : ins.escala[k].nombre.replaceAll(' ', '\n'),
                              textAlign: TextAlign.center,
                              maxLines: 3,

                              style: TextStyle(
                                fontSize: ancho ? 12.5 : 11,
                                fontWeight: FontWeight.w700,
                                color: colorNivel(k, n),
                              ),
                            ),
                          ),
                          Text(
                            '${numeroCorto(ins.escala[k].puntos)} pts',
                            style: TextStyle(
                              fontSize: 11,
                              color: colorNivel(k, n),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            for (final (i, it) in ins.items.indexed)
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 8, 6, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${i + 1}. ${it.texto}',
                          style: TextStyle(
                            fontSize: ancho ? 14 : 12.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                        if (ins.ponderada && suma > 0)
                          Text(
                            'Vale ${numeroCorto(ins.pesoDe(it) / suma * 100)} %',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: KipuColores.gris,
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (var k = 0; k < n; k++) celda(it, k),
                ],
              ),
          ],
        );

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Puntaje: ${numeroCorto(obtenidos)} de ${numeroCorto(maximo)}'
                      '${marcados < ins.items.length ? ' · faltan ${ins.items.length - marcados}' : ''}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _descriptores = !verTexto),
                    child: Text(
                      verTexto ? 'Ocultar descriptores' : 'Ver descriptores',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (verTexto && !ancho)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: colCriterio + 150.0 * n, child: tabla),
                )
              else
                tabla,
            ],
          ),
        );
      },
    );
  }
}
