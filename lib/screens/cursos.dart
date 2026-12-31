import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';

import '../data/database.dart';
import '../data/evaluacion_db.dart';
import '../data/paises.dart';
import '../data/registro_cneb.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/cuadrito.dart';
import '../widgets/selector_color.dart';
import '../widgets/ventana.dart';
import 'pasar_anio.dart';
import 'registro.dart';

class MisCursos extends StatefulWidget {
  const MisCursos({super.key});

  @override
  State<MisCursos> createState() => _MisCursosState();
}

class _MisCursosState extends State<MisCursos> {
  bool _editando = false;
  bool _menuAbierto = false;

  // Se crean una sola vez: si se crean en build, cada toque vuelve a
  // consultar la base de datos y la pantalla parpadea.
  final _colegios = db.verColegios();
  final _activo = db.verAjuste('colegio_activo');
  final _orden = db.verAjuste('orden_cursos');
  final _ordenBoton = db.verAjuste('orden_cursos');
  final _cursos = db.verCursos();
  final _anios = db.verAnios();
  final _aniosAviso = db.verAnios();
  final _avisoCerrado = db.verAjuste('aviso_anio_cerrado');
  final _indicadores = db.verIndicadoresCursos();

  void _cerrarMenu() => setState(() => _menuAbierto = false);

  /// Las pestañas de colegios quedan ocultas arriba; se ven al deslizar hacia abajo.
  static const _altoPestanas = 60.0;
  final _scroll = ScrollController(initialScrollOffset: _altoPestanas);

  void _mostrarPestanas() => _scroll.animateTo(
    0,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  void _ocultarPestanas() {
    if (_scroll.hasClients && _scroll.offset < _altoPestanas) {
      _scroll.animateTo(
        _altoPestanas,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pantalla = Scaffold(
      appBar: AppBar(
        title: const Text('Mis cursos'),
        actions: [
          StreamBuilder(
            stream: _anios,
            builder: (context, snap) => switch (snap.data) {
              final a? when a.anios.isNotEmpty => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: BotonAnio(activo: a.activo, anios: a.anios),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
          StreamBuilder<String?>(
            stream: _ordenBoton,
            builder: (context, snap) => Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _BotonOrdenar(orden: snap.data ?? 'grado'),
            ),
          ),
        ],
      ),
      body: _cuerpo(context),
    );
    final flotante = StreamBuilder<List<Colegio>>(
      stream: _colegios,
      builder: (context, snap) {
        if ((snap.data ?? []).isEmpty) return const SizedBox.shrink();
        return _BotonFlotante(
          editando: _editando,
          abierto: _menuAbierto,
          onPrincipal: () => setState(() {
            if (_editando) {
              _editando = false;
            } else {
              _menuAbierto = !_menuAbierto;
            }
          }),
          opciones: [
            _Opcion(
              'Nuevo colegio',
              KipuIcono.colegio,
              const Color(0xFF12A58C),
              () {
                _cerrarMenu();
                crearColegio(context);
              },
            ),
            _Opcion(
              'Editar mis cursos',
              KipuIcono.editar,
              const Color(0xFF4F5BD5),
              () {
                setState(() {
                  _menuAbierto = false;
                  _editando = true;
                });
              },
            ),
          ],
        );
      },
    );
    return Stack(
      children: [
        pantalla,
        // Velo oscuro detrás del menú flotante; cubre toda la pantalla
        // y al tocarlo se cierra.
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !_menuAbierto,
            child: AnimatedOpacity(
              opacity: _menuAbierto ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: GestureDetector(
                onTap: _cerrarMenu,
                child: Container(color: Colors.black.withValues(alpha: .32)),
              ),
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16 + MediaQuery.paddingOf(context).bottom,
          child: flotante,
        ),
      ],
    );
  }

  Widget _cuerpo(BuildContext context) {
    return StreamBuilder<List<Colegio>>(
      stream: _colegios,
      builder: (context, snapCol) => StreamBuilder<String?>(
        stream: _activo,
        builder: (context, snapAct) => StreamBuilder<String?>(
          stream: _orden,
          builder: (context, snapOrd) => StreamBuilder<List<CursoConColegio>>(
            stream: _cursos,
            builder: (context, snapCur) =>
                StreamBuilder<Map<int, IndicadoresCurso>>(
                  stream: _indicadores,
                  builder: (context, snapInd) {
                    final colegios = snapCol.data ?? [];
                    if (colegios.isEmpty) {
                      return snapCol.hasData
                          ? _Vacio(onCrear: () => crearColegio(context))
                          : const SizedBox.shrink();
                    }
                    final activo = colegioActivo(colegios, snapAct.data);
                    final todos = snapCur.data ?? [];
                    final cursos = todos
                        .where((c) => c.colegio.id == activo.id)
                        .toList();
                    final orden = snapOrd.data ?? 'grado';
                    final color = colorColegio(colegios, activo.id);
                    return LayoutBuilder(
                      builder: (context, caja) => ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                        children: [
                          SizedBox(
                            height: 44,
                            child: _PestanasColegios(
                              colegios: colegios,
                              cursos: todos,
                              activo: activo,
                              onElegido: _ocultarPestanas,
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Siempre hay espacio para esconder las pestañas.
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: caja.maxHeight - 114,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 200),
                                  child: _editando
                                      ? const _AvisoEdicion()
                                      : const SizedBox(width: double.infinity),
                                ),
                                StreamBuilder(
                                  stream: _aniosAviso,
                                  builder: (context, a) =>
                                      StreamBuilder<String?>(
                                        stream: _avisoCerrado,
                                        builder: (context, x) =>
                                            a.data == null ||
                                                x.connectionState ==
                                                    ConnectionState.waiting
                                            ? const SizedBox.shrink()
                                            : AvisoAnio(
                                                activo: a.data!.activo,
                                                anios: a.data!.anios,
                                                cerrado: x.data,
                                              ),
                                      ),
                                ),
                                _BannerColegio(
                                  colegio: activo,
                                  color: color,
                                  onCambiar: colegios.length > 1
                                      ? _mostrarPestanas
                                      : null,
                                  cursos: cursos,
                                  indicadores: snapInd.data ?? {},
                                ),
                                const SizedBox(height: 6),
                                _GrillaCursos(
                                  cursos: cursos,
                                  indicadores: snapInd.data ?? {},
                                  orden: orden,
                                  color: color,
                                  editando: _editando,
                                  onAgregar: () =>
                                      crearCurso(context, colegioId: activo.id),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
          ),
        ),
      ),
    );
  }
}

class _Opcion {
  final String texto;
  final KipuIcono icono;
  final Color color;
  final VoidCallback onTap;
  const _Opcion(this.texto, this.icono, this.color, this.onTap);
}

/// Botón flotante que se despliega hacia arriba como globos.
class _BotonFlotante extends StatelessWidget {
  final bool editando;
  final bool abierto;
  final VoidCallback onPrincipal;
  final List<_Opcion> opciones;

  const _BotonFlotante({
    required this.editando,
    required this.abierto,
    required this.onPrincipal,
    required this.opciones,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < opciones.length; i++)
          _Globo(
            opcion: opciones[i],
            visible: abierto,
            retraso: (opciones.length - 1 - i) * 40,
          ),
        FloatingActionButton.extended(
          onPressed: onPrincipal,
          backgroundColor: editando ? const Color(0xFF16A37F) : null,
          icon: KipuIcon(
            editando
                ? KipuIcono.check
                : (abierto ? KipuIcono.cerrar : KipuIcono.editar),
            color: Colors.white,
          ),
          label: Text(editando ? 'Listo' : (abierto ? 'Cerrar' : 'Editar')),
        ),
      ],
    );
  }
}

class _Globo extends StatelessWidget {
  final _Opcion opcion;
  final bool visible;
  final int retraso;
  const _Globo({
    required this.opcion,
    required this.visible,
    required this.retraso,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      child: !visible
          ? const SizedBox(width: 0, height: 0)
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 200 + retraso),
              curve: Curves.easeOutBack,
              builder: (context, t, child) => Opacity(
                opacity: t.clamp(0, 1),
                child: Transform.translate(
                  offset: Offset(0, 20 * (1 - t)),
                  child: child,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12, right: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Material(
                      color: Colors.white,
                      elevation: 3,
                      shadowColor: Colors.black26,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: opcion.onTap,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          child: Text(
                            opcion.texto,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Material(
                      shape: const CircleBorder(),
                      elevation: 3,
                      clipBehavior: Clip.antiAlias,
                      child: Ink(
                        decoration: BoxDecoration(
                          gradient: degradadoSeccion(opcion.color),
                        ),
                        child: InkWell(
                          onTap: opcion.onTap,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: KipuIcon(
                              opcion.icono,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _AvisoEdicion extends StatelessWidget {
  const _AvisoEdicion();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Cuadrito(KipuIcono.editar, Color(0xFF4F5BD5), tam: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Modo edición',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                Text(
                  'Toca la X para eliminar un curso o agrega uno nuevo. '
                  'Para el colegio usa el botón ⋮.',
                  style: TextStyle(color: KipuColores.gris, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  final VoidCallback onCrear;
  const _Vacio({required this.onCrear});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            KipuIcon(KipuIcono.colegio, size: 64, color: KipuColores.morado),
            const SizedBox(height: 18),
            const Text(
              'Aún no tienes colegios',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(
              'Crea el colegio donde enseñas y luego agrega tus cursos y secciones.',
              textAlign: TextAlign.center,
              style: TextStyle(color: KipuColores.gris),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onCrear,
              icon: const KipuIcon(KipuIcono.agregar, color: Colors.white),
              label: const Text('Crear colegio'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Colores que el docente puede elegir para cada colegio.
const coloresColegio = [
  Color(0xFF1F5FD1), // azul italiano
  Color(0xFF14B8A6), // turquesa
  Color(0xFF10B981), // esmeralda
  Color(0xFFF59E0B), // ámbar
  Color(0xFFF97316), // naranja
  Color(0xFFF2654A), // coral
  Color(0xFFDB2777), // frambuesa
  Color(0xFF7C3AED), // violeta
];

/// Color del colegio: el que eligió el docente o uno según el orden de creación.
Color colorColegio(List<Colegio> colegios, int id) {
  final elegido = colegios.where((c) => c.id == id).firstOrNull?.color;
  if (elegido != null) return Color(elegido);
  final ids = colegios.map((c) => c.id).toList()..sort();
  final i = ids.indexOf(id);
  return coloresColegio[(i < 0 ? 0 : i) % coloresColegio.length];
}

/// Colegio elegido en Mis cursos; si no hay uno guardado, el primero.
Colegio colegioActivo(List<Colegio> colegios, String? guardado) =>
    colegios.firstWhere(
      (c) => c.id.toString() == guardado,
      orElse: () => colegios.first,
    );

class _PestanasColegios extends StatelessWidget {
  final List<Colegio> colegios;
  final List<CursoConColegio> cursos;
  final Colegio activo;
  final VoidCallback onElegido;
  const _PestanasColegios({
    required this.colegios,
    required this.cursos,
    required this.activo,
    required this.onElegido,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Builder(
        builder: (context) {
          final cantidades = <int, int>{};
          for (final x in cursos) {
            cantidades[x.colegio.id] = (cantidades[x.colegio.id] ?? 0) + 1;
          }
          return ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            children: [
              for (final c in colegios)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _Pestana(
                    texto: c.nombre,
                    color: colorColegio(colegios, c.id),
                    cantidad: cantidades[c.id] ?? 0,
                    elegida: c.id == activo.id,
                    onTap: () {
                      db.guardarAjuste('colegio_activo', c.id.toString());
                      onElegido();
                    },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    side: BorderSide(
                      color: KipuColores.morado.withValues(alpha: .4),
                      width: 1.5,
                    ),
                  ),
                  onPressed: () => crearColegio(context),
                  icon: KipuIcon(
                    KipuIcono.agregar,
                    size: 18,
                    color: KipuColores.morado,
                  ),
                  label: const Text('Colegio'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Pestana extends StatelessWidget {
  final String texto;
  final Color color;
  final int cantidad;
  final bool elegida;
  final VoidCallback onTap;
  const _Pestana({
    required this.texto,
    required this.color,
    required this.cantidad,
    required this.elegida,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tinta = elegida ? textoSobre(color) : KipuColores.tinta;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: elegida ? color : Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: elegida
            ? [
                BoxShadow(
                  color: color.withValues(alpha: .35),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: elegida ? tinta : color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                texto,
                style: TextStyle(
                  color: tinta,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: elegida
                      ? tinta.withValues(alpha: .18)
                      : KipuColores.moradoClaro,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$cantidad',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: elegida ? tinta : KipuColores.gris,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _ordenes = {
  'grado': 'Grado y sección',
  'nombre': 'Nombre del curso',
  'horario': 'Según mi horario',
};

/// Nombre corto para el botón: «Ordenar: Horario».
const _ordenesCorto = {
  'grado': 'Grado',
  'nombre': 'Nombre',
  'horario': 'Horario',
};

const _ordenesIcono = {
  'grado': (KipuIcono.secciones, Color(0xFF4F5BD5)),
  'nombre': (KipuIcono.libro, Color(0xFF12A58C)),
  'horario': (KipuIcono.horario, Color(0xFFF39C12)),
};

class _BotonOrdenar extends StatelessWidget {
  final String orden;
  const _BotonOrdenar({required this.orden});

  @override
  Widget build(BuildContext context) {
    final corto = MediaQuery.sizeOf(context).width < 700;
    return PopupMenuButton<String>(
      tooltip: 'Ordenar cursos',
      color: Colors.white,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (v) => db.guardarAjuste('orden_cursos', v),
      itemBuilder: (_) => [
        const PopupMenuItem(
          enabled: false,
          height: 30,
          child: Text(
            'ORDENAR CURSOS POR',
            style: TextStyle(fontSize: 11, color: KipuColores.gris),
          ),
        ),
        for (final e in _ordenes.entries)
          PopupMenuItem(
            value: e.key,
            child: Row(
              children: [
                Cuadrito(
                  _ordenesIcono[e.key]!.$1,
                  _ordenesIcono[e.key]!.$2,
                  tam: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    e.value,
                    style: TextStyle(
                      fontWeight: e.key == orden
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: e.key == orden ? KipuColores.moradoOscuro : null,
                    ),
                  ),
                ),
                if (e.key == orden)
                  KipuIcon(
                    KipuIcono.check,
                    size: 18,
                    color: KipuColores.morado,
                  ),
              ],
            ),
          ),
      ],
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: corto ? KipuColores.moradoClaro : Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            KipuIcon(
              KipuIcono.ordenar,
              size: 18,
              color: KipuColores.moradoOscuro,
            ),
            const SizedBox(width: 4),
            Text(
              corto ? 'Ordenar' : 'Ordenar: ${_ordenesCorto[orden] ?? 'Grado'}',
              style: TextStyle(
                color: KipuColores.moradoOscuro,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerColegio extends StatelessWidget {
  final Colegio colegio;
  final Color color;
  final List<CursoConColegio> cursos;
  final Map<int, IndicadoresCurso> indicadores;
  final VoidCallback? onCambiar;
  const _BannerColegio({
    required this.colegio,
    required this.color,
    this.onCambiar,
    required this.cursos,
    required this.indicadores,
  });

  @override
  Widget build(BuildContext context) {
    final alumnos = cursos.fold(0, (a, c) => a + c.totalEstudiantes);
    var presentes = 0, registros = 0;
    for (final c in cursos) {
      presentes += indicadores[c.curso.id]?.presentes ?? 0;
      registros += indicadores[c.curso.id]?.registros ?? 0;
    }
    final niveles = cursos.map((c) => c.curso.nivel).toSet().join(' y ');
    final ancho = MediaQuery.sizeOf(context).width >= 700;
    final detalle = [
      if ((colegio.lugar ?? '').isNotEmpty) colegio.lugar!,
      if (ancho && niveles.isNotEmpty) niveles,
      if (!ancho) '${cursos.length} ${cursos.length == 1 ? 'curso' : 'cursos'}',
      if (!ancho) '$alumnos alumnos',
    ].join(' · ');
    final tinta = textoSobre(color);
    return Container(
      padding: EdgeInsets.fromLTRB(22, ancho ? 18 : 14, 6, ancho ? 18 : 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color,
            Color.lerp(color, Colors.black, esClaro(color) ? .06 : .18)!,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onCambiar,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          colegio.nombre,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tinta,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (onCambiar != null)
                        KipuIcon(KipuIcono.abajo, color: tinta),
                    ],
                  ),
                ),
                if (detalle.isNotEmpty)
                  Text(
                    detalle,
                    style: TextStyle(
                      color: tinta.withValues(alpha: .75),
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
          ),
          if (ancho) ...[
            _Dato('${cursos.length}', 'cursos', tinta),
            _Dato('$alumnos', 'alumnos', tinta),
            if (registros > 0)
              _Dato(
                '${(presentes * 100 / registros).round()}%',
                'asistencia',
                tinta,
              ),
          ],
          const SizedBox(width: 10),
          PopupMenuButton<String>(
            tooltip: 'Opciones del colegio',
            position: PopupMenuPosition.under,
            offset: const Offset(0, 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            color: Colors.white,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tinta.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.more_vert, color: tinta, size: 22),
            ),
            onSelected: (v) async {
              switch (v) {
                case 'editar':
                  await editarColegio(context, colegio);
                case 'curso':
                  await crearCurso(context, colegioId: colegio.id);
                case 'borrar':
                  if (await _confirmarBorrarColegio(context, colegio, cursos)) {
                    await db.borrarColegio(colegio.id);
                  }
              }
            },
            itemBuilder: (_) => [
              _item(
                'editar',
                KipuIcono.editar,
                'Editar colegio',
                const Color(0xFF4F5BD5),
              ),
              _item(
                'curso',
                KipuIcono.agregar,
                'Agregar curso',
                const Color(0xFF12A58C),
              ),
              const PopupMenuDivider(),
              _item(
                'borrar',
                KipuIcono.borrar,
                'Eliminar colegio',
                const Color(0xFFE5566B),
                peligro: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _item(
    String valor,
    KipuIcono icono,
    String texto,
    Color color, {
    bool peligro = false,
  }) => PopupMenuItem(
    value: valor,
    child: Row(
      children: [
        Cuadrito(icono, color, tam: 28),
        const SizedBox(width: 12),
        Text(
          texto,
          style: TextStyle(
            color: peligro ? color : KipuColores.tinta,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class _Dato extends StatelessWidget {
  final String valor;
  final String texto;
  final Color tinta;
  const _Dato(this.valor, this.texto, this.tinta);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(left: 10),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: tinta.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        Text(
          valor,
          style: TextStyle(
            color: tinta,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(texto, style: TextStyle(color: tinta, fontSize: 12)),
      ],
    ),
  );
}

/// Para borrar un colegio hay que escribir BORRAR, porque se lleva todo lo de adentro.
Future<bool> _confirmarBorrarColegio(
  BuildContext context,
  Colegio colegio,
  List<CursoConColegio> cursos,
) async {
  final estudiantes = cursos.fold(0, (a, c) => a + c.totalEstudiantes);
  final texto = TextEditingController();
  const rojo = Color(0xFFE5566B);
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final listo = texto.text.trim().toUpperCase() == 'BORRAR';
        return DialogoKipu(
          icono: KipuIcono.borrar,
          color: rojo,
          titulo: '¿Eliminar ${colegio.nombre}?',
          ancho: 380,
          contenido: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Se borrará todo lo que está dentro de este colegio: '
                '${cursos.length} ${cursos.length == 1 ? 'curso' : 'cursos'} y '
                '$estudiantes ${estudiantes == 1 ? 'estudiante' : 'estudiantes'}, '
                'con su asistencia y sus notas. No se puede deshacer.',
              ),
              const SizedBox(height: 16),
              const Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'Para confirmar, escribe '),
                    TextSpan(
                      text: 'BORRAR',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: rojo,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: texto,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(hintText: 'BORRAR'),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
          acciones: [
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: rojo),
              onPressed: listo ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Eliminar todo'),
            ),
          ],
        );
      },
    ),
  );
  return r ?? false;
}

class _GrillaCursos extends StatelessWidget {
  final List<CursoConColegio> cursos;
  final Map<int, IndicadoresCurso> indicadores;
  final String orden;
  final Color color;
  final bool editando;
  final VoidCallback onAgregar;

  const _GrillaCursos({
    required this.cursos,
    required this.indicadores,
    required this.orden,
    required this.color,
    required this.editando,
    required this.onAgregar,
  });

  /// Posición del grado dentro de su nivel (Inicial, Primaria, Secundaria).
  static int _posGrado(Curso c) {
    final pais = paises.firstWhere(
      (p) => p.grados[c.nivel]?.contains(c.grado) ?? false,
      orElse: () => peru,
    );
    final n = pais.grados.keys.toList().indexOf(c.nivel);
    final g = pais.grados[c.nivel]?.indexOf(c.grado) ?? -1;
    return (n < 0 ? 9 : n) * 100 + (g < 0 ? 99 : g);
  }

  /// Agrupa y ordena los cursos según lo que eligió el docente.
  List<(String?, List<CursoConColegio>)> _grupos(DateTime ahora) {
    int porGrado(CursoConColegio a, CursoConColegio b) {
      final g = _posGrado(a.curso).compareTo(_posGrado(b.curso));
      return g != 0 ? g : a.curso.seccion.compareTo(b.curso.seccion);
    }

    final lista = [...cursos];
    switch (orden) {
      case 'nombre':
        lista.sort((a, b) {
          final n = a.curso.nombre.compareTo(b.curso.nombre);
          return n != 0 ? n : porGrado(a, b);
        });
        return _agrupar(lista, (c) => c.curso.nombre.toUpperCase());
      case 'horario':
        DateTime clave(CursoConColegio c) {
          final p = indicadores[c.curso.id]?.proximaClase(ahora);
          if (p == null) return DateTime(9999);
          final partes = p.bloque.inicio.split(':').map(int.parse).toList();
          return DateTime(
            p.dia.year,
            p.dia.month,
            p.dia.day,
            partes[0],
            partes[1],
          );
        }
        lista.sort((a, b) => clave(a).compareTo(clave(b)));
        return [(null, lista)];
      default:
        lista.sort(porGrado);
        final variosNiveles =
            cursos.map((c) => c.curso.nivel).toSet().length > 1;
        return _agrupar(
          lista,
          (c) =>
              (variosNiveles
                      ? '${c.curso.nivel} · ${c.curso.grado}'
                      : c.curso.grado)
                  .toUpperCase(),
        );
    }
  }

  static List<(String?, List<CursoConColegio>)> _agrupar(
    List<CursoConColegio> lista,
    String Function(CursoConColegio) titulo,
  ) {
    final grupos = <(String?, List<CursoConColegio>)>[];
    for (final c in lista) {
      final t = titulo(c);
      if (grupos.isNotEmpty && grupos.last.$1 == t) {
        grupos.last.$2.add(c);
      } else {
        grupos.add((t, [c]));
      }
    }
    return grupos;
  }

  @override
  Widget build(BuildContext context) {
    if (cursos.isEmpty && !editando) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: _SinCursos(onAgregar: onAgregar),
      );
    }
    final ahora = DateTime.now();
    final grupos = _grupos(ahora);
    return LayoutBuilder(
      builder: (context, c) {
        final columnas = c.maxWidth >= 900 ? 3 : (c.maxWidth >= 560 ? 2 : 1);
        final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var g = 0; g < grupos.length; g++) ...[
              if (grupos[g].$1 != null) _TituloGrupo(grupos[g].$1!),
              if (grupos[g].$1 == null) const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final cc in grupos[g].$2)
                    SizedBox(
                      width: ancho,
                      child: TarjetaCurso(
                        datos: cc,
                        color: color,
                        indicadores: indicadores[cc.curso.id],
                        mostrarGrado: orden != 'grado',
                        editando: editando,
                      ),
                    ),
                  if (editando && g == grupos.length - 1)
                    SizedBox(
                      width: ancho,
                      child: _AgregarCurso(onTap: onAgregar),
                    ),
                ],
              ),
            ],
            if (editando && grupos.isEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                children: [
                  SizedBox(
                    width: ancho,
                    child: _AgregarCurso(onTap: onAgregar),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _TituloGrupo extends StatelessWidget {
  final String texto;
  const _TituloGrupo(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Row(
      children: [
        Text(
          texto,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            letterSpacing: .6,
            color: KipuColores.gris,
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(child: Divider(color: Color(0xFFDDD9EE), height: 1)),
      ],
    ),
  );
}

class _SinCursos extends StatelessWidget {
  final VoidCallback onAgregar;
  const _SinCursos({required this.onAgregar});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Text(
        'Aún no tienes cursos aquí.',
        style: TextStyle(color: KipuColores.gris),
      ),
      TextButton.icon(
        onPressed: onAgregar,
        icon: KipuIcon(KipuIcono.agregar, size: 18, color: KipuColores.morado),
        label: const Text('Agregar curso'),
      ),
    ],
  );
}

class _AgregarCurso extends StatelessWidget {
  final VoidCallback onTap;
  const _AgregarCurso({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: .9, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.scale(scale: t, child: child),
      child: Material(
        color: KipuColores.moradoClaro.withValues(alpha: .5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: KipuColores.morado.withValues(alpha: .5),
            width: 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: SizedBox(
            height: 104,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                KipuIcon(
                  KipuIcono.agregar,
                  color: KipuColores.morado,
                  size: 32,
                ),
                const SizedBox(height: 8),
                Text(
                  'Agregar curso',
                  style: TextStyle(
                    color: KipuColores.moradoOscuro,
                    fontWeight: FontWeight.w600,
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

class TarjetaCurso extends StatelessWidget {
  final CursoConColegio datos;
  final Color? color;
  final IndicadoresCurso? indicadores;
  final bool mostrarGrado;
  final bool editando;
  const TarjetaCurso({
    super.key,
    required this.datos,
    this.color,
    this.indicadores,
    this.mostrarGrado = true,
    this.editando = false,
  });

  static const _dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  @override
  Widget build(BuildContext context) {
    final cur = datos.curso;
    final tono = color ?? KipuColores.morado;
    final ahora = DateTime.now();
    final proxima = indicadores?.proximaClase(ahora);
    final pct = indicadores?.pctAsistencia;
    final enC = indicadores?.enC ?? 0;
    final subtitulo = mostrarGrado
        ? '${cur.grado} · ${cur.nivel}'
        : (cur.area ?? cur.nivel);
    final tarjeta = Card(
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => RegistroCurso(datos: datos)),
        ),
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: tono, width: 5)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tono,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'SECCIÓN ${cur.seccion.toUpperCase()}',
                            style: TextStyle(
                              color: textoSobre(tono),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          cur.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          subtitulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: KipuColores.gris,
                          ),
                        ),
                      ],
                    ),
                  ),
                  KipuIcon(KipuIcono.flecha, color: tonoTexto(tono), size: 22),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (proxima != null)
                    _Ficha(
                      '${DateUtils.isSameDay(proxima.dia, ahora) ? 'Hoy' : _dias[proxima.dia.weekday - 1]} ${proxima.bloque.inicio}',
                      tono.withValues(alpha: .14),
                      tonoTexto(tono),
                    ),
                  _Ficha(
                    '${datos.totalEstudiantes} alumnos',
                    const Color(0xFFF0EEF6),
                    KipuColores.gris,
                  ),
                  if (pct != null)
                    _Ficha(
                      '$pct% asist.',
                      const Color(0xFFDDF6EE),
                      const Color(0xFF12936F),
                    ),
                  if (enC > 0)
                    Tooltip(
                      message:
                          '$enC ${enC == 1 ? 'estudiante' : 'estudiantes'} '
                          'con C (en inicio)',
                      child: _Ficha(
                        '$enC en C',
                        const Color(0xFFFFEBDD),
                        const Color(0xFFD96D1F),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!editando) return tarjeta;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        tarjeta,
        Positioned(
          top: -8,
          right: -8,
          child: Material(
            color: const Color(0xFFE5566B),
            shape: const CircleBorder(),
            elevation: 2,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () async {
                if (await confirmar(
                  context,
                  '¿Eliminar ${cur.nombre} ${cur.grado} ${cur.seccion}?',
                  'Se borrarán sus ${datos.totalEstudiantes} estudiantes, '
                      'su asistencia y sus notas.',
                )) {
                  await db.borrarCurso(cur.id);
                }
              },
              child: const Padding(
                padding: EdgeInsets.all(5),
                child: KipuIcon(
                  KipuIcono.cerrar,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Ficha extends StatelessWidget {
  final String texto;
  final Color fondo;
  final Color tinta;
  const _Ficha(this.texto, this.fondo, this.tinta);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: fondo,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: tinta,
      ),
    ),
  );
}

/// Pide confirmar algo. Lo que borra sale en rojo; lo demás, en morado.
Future<bool> confirmar(
  BuildContext context,
  String titulo,
  String texto, {
  String accion = 'Eliminar',
}) async {
  final borra = RegExp('^(Eliminar|Borrar|Quitar|Reemplazar)').hasMatch(accion);
  final sale = RegExp('^(Salir|Cerrar)').hasMatch(accion);
  return await preguntar(
        context,
        titulo: titulo,
        texto: texto,
        accion: accion,
        icono: borra
            ? KipuIcono.borrar
            : sale
            ? KipuIcono.salir
            : KipuIcono.ayuda,
        color: borra ? ColorAccion.borrar : null,
      ) ??
      false;
}

/// Ventana centrada con cabecera en el color general de la app.
Future<void> _ventana(BuildContext context, Widget contenido) {
  return showDialog(
    context: context,
    barrierColor: KipuColores.tinta.withValues(alpha: .45),
    builder: (ctx) => contenido,
  );
}

const _flechaLista = KipuIcon(
  KipuIcono.abajo,
  size: 20,
  color: KipuColores.gris,
);

/// Etiqueta encima del campo, como en la maqueta.
class _Campo extends StatelessWidget {
  final String etiqueta;
  final bool opcional;
  final Widget child;

  const _Campo(this.etiqueta, this.child, {this.opcional = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(
              text: etiqueta,
              children: [
                if (opcional)
                  const TextSpan(
                    text: ' (opcional)',
                    style: TextStyle(
                      color: KipuColores.gris,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

Future<void> crearColegio(BuildContext context) => _formColegio(context);

Future<void> editarColegio(BuildContext context, Colegio colegio) =>
    _formColegio(context, colegio: colegio);

Future<void> _formColegio(BuildContext context, {Colegio? colegio}) async {
  final form = GlobalKey<FormState>();
  final nombre = TextEditingController(text: colegio?.nombre);
  final lugar = TextEditingController(text: colegio?.lugar);
  var pais = paisPorCodigo(colegio?.pais);
  var gestion = colegio == null
      ? gestionPublica
      : await db.leerGestion(colegio.id);
  final oficiales = colegio == null
      ? const DatosOficiales()
      : await db.leerOficiales(colegio.id);
  final dre = TextEditingController(text: oficiales.dre);
  final ugel = TextEditingController(text: oficiales.ugel);
  final codigo = TextEditingController(text: oficiales.codigo);
  final colegios = await db.verColegios().first;
  // Al crear, se propone el primer color que nadie usa todavía.
  final usados = colegios.map((c) => colorColegio(colegios, c.id)).toSet();
  var color = colegio != null
      ? colorColegio(colegios, colegio.id)
      : coloresColegio.firstWhere(
          (c) => !usados.contains(c),
          orElse: () => coloresColegio.first,
        );
  if (!context.mounted) return;
  return _ventana(
    context,
    Ventana(
      icono: KipuIcono.colegio,
      titulo: colegio == null ? 'Nuevo colegio' : 'Editar colegio',
      subtitulo: colegio == null
          ? 'Completa los datos de tu colegio'
          : 'Cambia sus datos o su color',
      contenido: Builder(
        builder: (ctx) => Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Campo(
                'Nombre del colegio',
                TextFormField(
                  controller: nombre,
                  autofocus: colegio == null,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'Ej. Elite School',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Escribe el nombre' : null,
                ),
              ),
              StatefulBuilder(
                builder: (ctx, setState) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _Campo(
                            'País',
                            DropdownButtonFormField<Pais>(
                              initialValue: pais,
                              isExpanded: true,
                              icon: _flechaLista,
                              items: [
                                for (final p in paises)
                                  DropdownMenuItem(
                                    value: p,
                                    child: Text('${p.bandera} ${p.nombre}'),
                                  ),
                              ],
                              onChanged: (v) => setState(() => pais = v!),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _Campo(
                            'Distrito o ciudad',
                            opcional: true,
                            TextFormField(
                              controller: lugar,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                hintText: 'Ej. Huacho',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: KipuColores.moradoClaro,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Se cargan los niveles, grados y áreas del '
                        '${pais.curriculo}.',
                        style: TextStyle(
                          fontSize: 13,
                          color: KipuColores.moradoOscuro,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _Campo(
                'Gestión',
                StatefulBuilder(
                  builder: (ctx, setState) {
                    Widget opcion(String g, String t, String d) {
                      final on = gestion == g;
                      return Expanded(
                        child: Material(
                          color: on ? KipuColores.moradoClaro : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: on
                                  ? KipuColores.morado
                                  : const Color(0xFFE6E7F0),
                              width: 1.5,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() => gestion = g),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    d,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: KipuColores.gris,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    return Row(
                      children: [
                        opcion(
                          gestionPublica,
                          'Pública (estatal)',
                          'Colección CNEB · AD, A, B, C',
                        ),
                        const SizedBox(width: 10),
                        opcion(
                          gestionPrivada,
                          'Privada',
                          'Colección libre · 0 a 20',
                        ),
                      ],
                    );
                  },
                ),
              ),
              _Campo(
                'Color',
                StatefulBuilder(
                  builder: (ctx, setState) {
                    Widget circulo(Color c, {VoidCallback? onTap}) => InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onTap ?? () => setState(() => color = c),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c == color
                                ? KipuColores.tinta
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: c == color
                            ? KipuIcon(KipuIcono.check, color: textoSobre(c))
                            : null,
                      ),
                    );
                    Future<void> masColores() async {
                      final elegido = await elegirColor(
                        ctx,
                        actual: color,
                        nombre: nombre.text.trim().isEmpty
                            ? 'Mi colegio'
                            : nombre.text.trim(),
                        detalle: lugar.text.trim().isEmpty
                            ? null
                            : lugar.text.trim(),
                      );
                      if (elegido != null) setState(() => color = elegido);
                    }

                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final c in coloresColegio) circulo(c),
                        // Un color de "Más colores" se muestra antes del "+".
                        if (!coloresColegio.contains(color))
                          circulo(color, onTap: masColores),
                        Tooltip(
                          message: 'Más colores',
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: masColores,
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: KipuColores.morado.withValues(
                                    alpha: .5,
                                  ),
                                  width: 1.5,
                                ),
                              ),
                              child: KipuIcon(
                                KipuIcono.agregar,
                                color: KipuColores.morado,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              if (pais.codigo == 'PE') _Campo(
                'Para el encabezado del registro',
                opcional: true,
                Column(
                  children: [
                    Row(
                      children: [
                        for (final (i, (c, t, a)) in [
                          (dre, 'DRE', 'Ej. Lima Provincias'),
                          (ugel, 'UGEL', 'Ej. 09 Huaura'),
                        ].indexed) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: c,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: t,
                                hintText: a,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: codigo,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Código modular',
                        hintText: '7 dígitos',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              _Botones(
                texto: colegio == null ? 'Crear colegio' : 'Guardar cambios',
                onGuardar: () async {
                  if (!form.currentState!.validate()) return;
                  final ciudad = lugar.text.trim().isEmpty
                      ? null
                      : lugar.text.trim();
                  final datos = DatosOficiales(
                    dre: dre.text.trim(),
                    ugel: ugel.text.trim(),
                    codigo: codigo.text.trim(),
                  );
                  if (colegio == null) {
                    final id = await db.crearColegio(
                      nombre.text.trim(),
                      ciudad,
                      color: color.toARGB32(),
                      pais: pais.codigo,
                    );
                    await db.guardarAjuste('colegio_activo', id.toString());
                    await db.guardarGestion(id, gestion);
                    await db.guardarOficiales(id, datos);
                  } else {
                    await db.guardarGestion(colegio.id, gestion);
                    await db.guardarOficiales(colegio.id, datos);
                    await db.editarColegio(
                      colegio.id,
                      nombre.text.trim(),
                      ciudad,
                      color: color.toARGB32(),
                      pais: pais.codigo,
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> crearCurso(BuildContext context, {int? colegioId}) async {
  final colegios = await db.verColegios().first;
  if (!context.mounted) return;
  if (colegios.isEmpty) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Primero crea un colegio')));
    return crearColegio(context);
  }
  return _ventana(
    context,
    _FormCurso(colegios: colegios, colegioId: colegioId ?? colegios.first.id),
  );
}

class _FormCurso extends StatefulWidget {
  final List<Colegio> colegios;
  final int colegioId;
  const _FormCurso({required this.colegios, required this.colegioId});

  @override
  State<_FormCurso> createState() => _FormCursoState();
}

class _FormCursoState extends State<_FormCurso> {
  final _form = GlobalKey<FormState>();
  late int _colegio = widget.colegioId;
  String? _nivel;
  String? _grado;
  String? _seccion;
  String? _area;
  final _otraArea = TextEditingController();
  final _otraSeccion = TextEditingController();
  final _nombre = TextEditingController();

  bool get _esOtra => _area == opcionOtro;

  Pais get _pais =>
      paisPorCodigo(widget.colegios.firstWhere((c) => c.id == _colegio).pais);

  List<String> _areas(String? nivel) => [
    ...?_pais.areas[nivel],
    if (nivel != null) opcionOtro,
  ];

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final area = _esOtra ? _otraArea.text.trim() : _area!;
    final seccion = _seccion == opcionOtro
        ? _otraSeccion.text.trim().toUpperCase()
        : _seccion!;
    final nombre = _nombre.text.trim().isEmpty ? area : _nombre.text.trim();
    await db.crearCurso(
      CursosCompanion.insert(
        colegioId: _colegio,
        nivel: _nivel!,
        grado: _grado!,
        seccion: seccion,
        nombre: nombre,
        area: Value(area),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    String? requerido(String? v) => v == null ? 'Selecciona' : null;
    final colegio = widget.colegios.firstWhere((c) => c.id == _colegio);
    return Ventana(
      icono: KipuIcono.cursos,
      titulo: 'Nuevo curso',
      subtitulo: [colegio.nombre, colegio.lugar].nonNulls.join(' · '),
      contenido: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.colegios.length > 1)
              _Campo(
                'Colegio',
                DropdownButtonFormField<int>(
                  initialValue: _colegio,
                  isExpanded: true,
                  icon: _flechaLista,
                  items: [
                    for (final c in widget.colegios)
                      DropdownMenuItem(value: c.id, child: Text(c.nombre)),
                  ],
                  onChanged: (v) => setState(() {
                    _colegio = v!;
                    // Otro país puede tener otros niveles y áreas.
                    if (!_pais.grados.containsKey(_nivel)) {
                      _nivel = null;
                      _grado = null;
                      _area = null;
                    }
                  }),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Campo(
                    'Nivel',
                    DropdownButtonFormField<String>(
                      initialValue: _nivel,
                      isExpanded: true,
                      icon: _flechaLista,
                      hint: const Text('Selecciona'),
                      items: [
                        for (final n in _pais.grados.keys)
                          DropdownMenuItem(value: n, child: Text(n)),
                      ],
                      validator: requerido,
                      onChanged: (v) => setState(() {
                        _nivel = v;
                        _grado = null;
                        // Si el área no existe en el nuevo nivel, se limpia.
                        if (_area != null && !_areas(v).contains(_area)) {
                          _area = null;
                        }
                      }),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Campo(
                    'Grado',
                    DropdownButtonFormField<String>(
                      key: ValueKey(_nivel),
                      initialValue: _grado,
                      isExpanded: true,
                      icon: _flechaLista,
                      hint: const Text('Selecciona'),
                      items: [
                        for (final g
                            in _pais.grados[_nivel] ?? const <String>[])
                          DropdownMenuItem(value: g, child: Text(g)),
                      ],
                      validator: requerido,
                      onChanged: (v) => setState(() => _grado = v),
                    ),
                  ),
                ),
              ],
            ),
            _Campo(
              'Sección',
              FormField<String>(
                validator: (_) => _seccion == null ? 'Elige la sección' : null,
                builder: (campo) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in secciones)
                          _BotonSeccion(
                            s,
                            elegido: s == _seccion,
                            onTap: () {
                              setState(() => _seccion = s);
                              campo.didChange(s);
                            },
                          ),
                      ],
                    ),
                    if (campo.hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 4),
                        child: Text(
                          campo.errorText!,
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_seccion == opcionOtro)
              _Campo(
                'Escribe la sección',
                TextFormField(
                  controller: _otraSeccion,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(hintText: 'Ej. H, M, 12'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Escribe la sección' : null,
                ),
              ),
            _Campo(
              'Área curricular',
              DropdownButtonFormField<String>(
                key: ValueKey('area-$_nivel'),
                initialValue: _area,
                isExpanded: true,
                icon: _flechaLista,
                hint: Text(
                  _nivel == null ? 'Primero elige el nivel' : 'Selecciona',
                ),
                items: [
                  for (final a in _areas(_nivel))
                    DropdownMenuItem(value: a, child: Text(a)),
                ],
                validator: requerido,
                onChanged: (v) => setState(() => _area = v),
              ),
            ),
            if (_esOtra)
              _Campo(
                'Escribe el área',
                TextFormField(
                  controller: _otraArea,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Ej. Robótica, Ajedrez',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Escribe el área' : null,
                ),
              ),
            _Campo(
              'Nombre del curso',
              opcional: true,
              TextFormField(
                controller: _nombre,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Ej. Química, Física',
                ),
              ),
            ),
            const SizedBox(height: 6),
            _Botones(texto: 'Guardar curso', onGuardar: _guardar),
          ],
        ),
      ),
    );
  }
}

class _BotonSeccion extends StatelessWidget {
  final String texto;
  final bool elegido;
  final VoidCallback onTap;

  const _BotonSeccion(this.texto, {required this.elegido, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minWidth: 40),
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: elegido ? KipuColores.morado : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: elegido
                ? KipuColores.morado
                : KipuColores.morado.withValues(alpha: .3),
          ),
        ),
        // Center con widthFactor: el botón mide lo que su texto, no todo el ancho.
        child: Center(
          widthFactor: 1,
          child: Text(
            texto,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: elegido ? Colors.white : KipuColores.tinta,
            ),
          ),
        ),
      ),
    );
  }
}

class _Botones extends StatelessWidget {
  final String texto;
  final VoidCallback onGuardar;
  const _Botones({required this.texto, required this.onGuardar});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(onPressed: onGuardar, child: Text(texto)),
        ),
      ],
    );
  }
}
