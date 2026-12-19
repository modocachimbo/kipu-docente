import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/database.dart';
import '../main.dart' show db;

import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/ventana.dart';
import 'asistencia.dart';
import 'config_academica.dart';
import 'configuracion.dart';
import 'copias.dart';
import 'cursos.dart';
import 'diario.dart';
import 'evaluacion.dart' show PantallaEvaluacion;
import 'horario.dart';
import 'horario_datos.dart';
import 'inicio.dart';
import 'planificacion.dart';
import 'reportes.dart';

class _Seccion {
  final String titulo;
  final KipuIcono icono;
  final bool enBarra; // visible en la barra inferior del celular
  final String? grupo; // se muestra dentro de un menú desplegable
  final Widget Function() pantalla;

  const _Seccion(
    this.titulo,
    this.icono,
    this.pantalla, {
    this.enBarra = false,
    this.grupo,
  });
}

const _grupoConfig = 'Configuración';

final _secciones = <_Seccion>[
  _Seccion('Inicio', KipuIcono.inicio, () => const Inicio(), enBarra: true),
  _Seccion(
    'Mis cursos',
    KipuIcono.cursos,
    () => const MisCursos(),
    enBarra: true,
  ),
  _Seccion(
    'Asistencia',
    KipuIcono.asistencia,
    () => const PantallaAsistencia(),
    enBarra: true,
  ),
  _Seccion('Horario', KipuIcono.horario, () => const PantallaHorario()),
  _Seccion('Reportes', KipuIcono.reportes, () => const PantallaReportes()),
  _Seccion('Mi diario', KipuIcono.diario, () => const PantallaDiario()),
  _Seccion(
    'Planificación',
    KipuIcono.planificacion,
    () => const PantallaPlanificacion(),
  ),
  _Seccion(
    'Evaluación',
    KipuIcono.notas,
    () => const PantallaEvaluacion(),
    enBarra: true,
  ),
  _Seccion(
    'Académica',
    KipuIcono.estrella,
    () => const ConfigAcademicaPantalla(),
    grupo: _grupoConfig,
  ),
  _Seccion(
    'General',
    KipuIcono.engranaje,
    () => const Configuracion(),
    grupo: _grupoConfig,
  ),
  _Seccion('Sincronizar', KipuIcono.copia, () => const PantallaCopias()),
];

/// Sección abierta del menú; las pantallas a pantalla completa (como el
/// registro) la cambian desde su menú ☰.
final seccionShell = ValueNotifier<int>(0);

/// Abre la sección del menú con ese título (por ejemplo «General»).
void irASeccion(String titulo) {
  final i = _secciones.indexWhere((s) => s.titulo == titulo);
  if (i >= 0) seccionShell.value = i;
}

/// Menú de la app que se desliza encima de una pantalla completa.
class MenuCajon extends StatelessWidget {
  const MenuCajon({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      width: 280,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
      ),
      child: SafeArea(
        child: _MenuLateral(
          plegable: false,
          actual: seccionShell.value,
          onTap: (i) {
            Navigator.of(context).popUntil((r) => r.isFirst);
            seccionShell.value = i;
          },
        ),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int get _actual => seccionShell.value;

  void _ir(int i) => seccionShell.value = i;

  void _cambio() => setState(() {});

  Timer? _reloj;
  final _avisadas = <String>{};

  @override
  void initState() {
    super.initState();
    seccionShell.addListener(_cambio);
    _reloj = Timer.periodic(const Duration(seconds: 30), (_) => _avisar());
  }

  @override
  void dispose() {
    seccionShell.removeListener(_cambio);
    _reloj?.cancel();
    super.dispose();
  }

  /// Aviso dentro de la app unos minutos antes de cada clase.
  Future<void> _avisar() async {
    final antes = int.tryParse(await db.leerAjuste('aviso_clase') ?? '') ?? 10;
    if (antes <= 0 || !mounted) return;
    final ahora = DateTime.now();
    final min = ahora.hour * 60 + ahora.minute;
    final hoy = '${ahora.year}-${ahora.month}-${ahora.day}';
    final clases = await db.verHorario().first;
    for (final (Horario h, CursoConColegio c) in clases) {
      final falta = minutos(h.inicio) - min;
      final clave = '$hoy-${h.id}';
      if (h.dia != ahora.weekday || falta <= 0 || falta > antes) continue;
      if (!_avisadas.add(clave) || !mounted) continue;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 10),
          content: Row(
            children: [
              const KipuIcon(KipuIcono.campana, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'En $falta min: ${c.curso.nombre} ${aula(c.curso)} · '
                  '${c.colegio.nombre} (${h.inicio})',
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: 'Ver horario',
            onPressed: () =>
                _ir(_secciones.indexWhere((s) => s.titulo == 'Horario')),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width >= 900;
    final pantalla = KeyedSubtree(
      key: ValueKey(_actual),
      child: _secciones[_actual].pantalla(),
    );

    if (ancho) {
      return Scaffold(
        body: Row(
          children: [
            _MenuLateral(actual: _actual, onTap: _ir),
            Expanded(child: pantalla),
          ],
        ),
      );
    }

    // Celular: barra inferior con las secciones principales + "Más".
    final enBarra = [
      for (var i = 0; i < _secciones.length; i++)
        if (_secciones[i].enBarra) i,
    ];
    final idxBarra = enBarra.indexOf(_actual);
    final elegido = idxBarra == -1 ? enBarra.length : idxBarra;
    // Barra flotante en forma de píldora, como la de Telegram.
    return Scaffold(
      body: pantalla,
      extendBody: false,
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(34),
            border: Border.all(color: const Color(0xFFE6E5EF)),
            boxShadow: [
              BoxShadow(
                color: KipuColores.tinta.withValues(alpha: .10),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: NavigationBar(
              height: 66,
              backgroundColor: Colors.white.withValues(alpha: .96),
              labelTextStyle: WidgetStateProperty.resolveWith(
                (e) => TextStyle(
                  fontSize: 12,
                  fontWeight: e.contains(WidgetState.selected)
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: e.contains(WidgetState.selected)
                      ? KipuColores.morado
                      : KipuColores.tinta,
                ),
              ),
              selectedIndex: elegido,
              onDestinationSelected: (i) {
                if (i < enBarra.length) {
                  _ir(enBarra[i]);
                } else {
                  _mostrarMas(context);
                }
              },
              destinations: [
                for (final i in enBarra)
                  NavigationDestination(
                    icon: KipuIcon(
                      _secciones[i].icono,
                      color: KipuColores.tinta,
                    ),
                    selectedIcon: KipuIcon(
                      _secciones[i].icono,
                      color: KipuColores.morado,
                    ),
                    label: _secciones[i].titulo,
                  ),
                NavigationDestination(
                  icon: KipuIcon(KipuIcono.mas, color: KipuColores.tinta),
                  selectedIcon: KipuIcon(
                    KipuIcono.mas,
                    color: KipuColores.morado,
                  ),
                  label: 'Más',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _mostrarMas(BuildContext context) {
    ventanaCentrada(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < _secciones.length; i++)
              if (_secciones[i].grupo != null &&
                  _secciones[i - 1].grupo == null)
                ExpansionTile(
                  shape: const Border(),
                  initiallyExpanded: _secciones[_actual].grupo == _grupoConfig,
                  leading: Cuadrito(
                    KipuIcono.ajustes,
                    colorSeccion(_grupoConfig),
                    tam: 32,
                  ),
                  title: const Text(
                    _grupoConfig,
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  children: [
                    for (var j = 0; j < _secciones.length; j++)
                      if (_secciones[j].grupo == _secciones[i].grupo)
                        ListTile(
                          contentPadding: const EdgeInsets.only(left: 56),
                          leading: Cuadrito(
                            _secciones[j].icono,
                            colorSeccion(_secciones[j].titulo),
                            tam: 28,
                          ),
                          title: Text(_secciones[j].titulo),
                          onTap: () {
                            Navigator.pop(ctx);
                            _ir(j);
                          },
                        ),
                  ],
                )
              else if (!_secciones[i].enBarra && _secciones[i].grupo == null)
                ListTile(
                  leading: Cuadrito(
                    _secciones[i].icono,
                    colorSeccion(_secciones[i].titulo),
                    tam: 32,
                  ),
                  title: Text(
                    _secciones[i].titulo,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _ir(i);
                  },
                ),
          ],
        ),
      ),
    );
  }
}

/// Menú de la PC. Se pliega a una barrita de íconos y recuerda cómo lo
/// dejó el docente.
class _MenuLateral extends StatefulWidget {
  final int actual;
  final ValueChanged<int> onTap;

  /// En el cajón del registro siempre va abierto.
  final bool plegable;

  const _MenuLateral({
    required this.actual,
    required this.onTap,
    this.plegable = true,
  });

  @override
  State<_MenuLateral> createState() => _MenuLateralState();
}

class _MenuLateralState extends State<_MenuLateral> {
  late bool _abierto = _secciones[widget.actual].grupo == _grupoConfig;
  bool _plegado = false;

  static const _clavePlegado = 'menu_plegado';

  @override
  void initState() {
    super.initState();
    if (widget.plegable) {
      db.leerAjuste(_clavePlegado).then((v) {
        if (mounted && v == '1') setState(() => _plegado = true);
      });
    }
  }

  void _plegar() {
    setState(() => _plegado = !_plegado);
    db.guardarAjuste(_clavePlegado, _plegado ? '1' : '0');
  }

  Widget _item(
    String titulo,
    KipuIcono icono,
    bool activo,
    VoidCallback tap, {
    bool hijo = false,
    Widget? cola,
  }) {
    return _ItemMenu(
      titulo: titulo,
      icono: icono,
      color: colorSeccion(titulo),
      activo: activo,
      plegado: _plegado,
      hijo: hijo,
      cola: cola,
      onTap: tap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final plegado = _plegado;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      width: plegado ? 84 : 250,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        plegado ? 14 : 18,
        22,
        plegado ? 14 : 18,
        18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 52,
            child: Row(
              children: [
                if (widget.plegable)
                  Tooltip(
                    message: plegado ? 'Abrir menú' : 'Plegar menú',
                    child: IconButton(
                      onPressed: _plegar,
                      style:
                          IconButton.styleFrom(
                            fixedSize: const Size(48, 48),
                            backgroundColor: KipuColores.fondo,
                          ).copyWith(
                            // Gris suave al pasar o pulsar; sin el color del tema
                            // ni el resaltado que se quedaba pegado tras el clic.
                            overlayColor: WidgetStateProperty.resolveWith(
                              (e) => e.contains(WidgetState.pressed)
                                  ? KipuColores.tinta.withValues(alpha: .08)
                                  : e.contains(WidgetState.hovered)
                                  ? KipuColores.tinta.withValues(alpha: .05)
                                  : Colors.transparent,
                            ),
                          ),
                      icon: AnimatedRotation(
                        turns: plegado ? .5 : 0,
                        duration: const Duration(milliseconds: 260),
                        child: KipuIcon(
                          KipuIcono.menu,
                          size: 22,
                          color: KipuColores.tinta,
                        ),
                      ),
                    ),
                  ),
                // El logo entra y sale con un fundido al plegar.
                Expanded(
                  child: ClipRect(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: plegado ? 0 : 1,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: OverflowBox(
                            alignment: Alignment.centerLeft,
                            maxWidth: 160,
                            child: SvgPicture.asset(
                              'assets/logo/kipu-logo-horizontal.svg',
                              height: 40,
                              semanticsLabel: 'Kipu Docente',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Expanded(
            // Sin barra de desplazamiento: se baja con la rueda o el dedo.
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context)
                  .copyWith(scrollbars: false),
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  for (var i = 0; i < _secciones.length; i++) ...[
                    if (!plegado &&
                        _secciones[i].grupo != null &&
                        (i == 0 || _secciones[i - 1].grupo == null))
                      _item(
                        _grupoConfig,
                        KipuIcono.ajustes,
                        false,
                        () => setState(() => _abierto = !_abierto),
                        cola: AnimatedRotation(
                          turns: _abierto ? .5 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: KipuIcon(
                            KipuIcono.abajo,
                            size: 18,
                            color: KipuColores.gris,
                          ),
                        ),
                      ),
                    if (_secciones[i].grupo == null || _abierto || plegado)
                      _item(
                        _secciones[i].titulo,
                        _secciones[i].icono,
                        i == widget.actual,
                        () => widget.onTap(i),
                        hijo: !plegado && _secciones[i].grupo != null,
                      ),
                  ],
                ],
              ),
            ),
          ),
          _item('Ayuda', KipuIcono.ayuda, false, () => mostrarAyuda(context)),
        ],
      ),
    );
  }
}

/// Una fila del menú: cuadrito de color con el ícono y el nombre. Plegado
/// solo queda el cuadrito, con el nombre al pasar el mouse.
class _ItemMenu extends StatefulWidget {
  final String titulo;
  final KipuIcono icono;
  final Color color;
  final bool activo;
  final bool plegado;
  final bool hijo;
  final Widget? cola;
  final VoidCallback onTap;

  const _ItemMenu({
    required this.titulo,
    required this.icono,
    required this.color,
    required this.activo,
    required this.plegado,
    required this.hijo,
    required this.cola,
    required this.onTap,
  });

  @override
  State<_ItemMenu> createState() => _ItemMenuState();
}

class _ItemMenuState extends State<_ItemMenu> {
  bool _encima = false;

  @override
  Widget build(BuildContext context) {
    final activo = widget.activo;
    final tam = widget.hijo ? 32.0 : 36.0;
    final cuadrito = AnimatedScale(
      scale: _encima || activo ? 1.08 : 1,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: tam,
        height: tam,
        decoration: BoxDecoration(
          gradient: degradadoSeccion(widget.color),
          borderRadius: BorderRadius.circular(11),
          boxShadow: activo || _encima
              ? [
                  BoxShadow(
                    color: widget.color.withValues(alpha: .35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: KipuIcon(
            widget.icono,
            size: widget.hijo ? 18 : 20,
            color: Colors.white,
          ),
        ),
      ),
    );
    final fila = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 4),
      // Plegado, el cuadrito queda centrado en los 56 px del menú; así no
      // salta de lado al plegar y la píldora se encoge sin parpadeo.
      padding: EdgeInsets.symmetric(
        horizontal: widget.plegado ? (56 - tam) / 2 : 8,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: activo
            ? KipuColores.moradoClaro
            : _encima
            ? KipuColores.fondo
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          // Mientras se pliega, el texto desaparece antes de que falte sitio.
          final conTexto = !widget.plegado && c.maxWidth > 150;
          return Row(
            children: [
              if (widget.hijo && conTexto) const SizedBox(width: 14),
              cuadrito,
              if (conTexto) ...[
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    widget.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
                      color: activo
                          ? KipuColores.moradoOscuro
                          : KipuColores.tinta,
                    ),
                  ),
                ),
                ?widget.cola,
              ],
            ],
          );
        },
      ),
    );
    return Tooltip(
      message: widget.plegado ? widget.titulo : '',
      waitDuration: const Duration(milliseconds: 300),
      preferBelow: false,
      child: MouseRegion(
        onEnter: (_) => setState(() => _encima = true),
        onExit: (_) => setState(() => _encima = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Semantics(
            button: true,
            selected: activo,
            label: widget.titulo,
            child: fila,
          ),
        ),
      ),
    );
  }
}

/// Guía corta de cada sección, desde «Ayuda» del menú.
Future<void> mostrarAyuda(BuildContext context) {
  const temas = [
    (
      KipuIcono.cursos,
      'Empieza en Mis cursos',
      'Crea tu colegio, sus cursos y secciones, y agrega a tus estudiantes '
          '(a mano o pegando la lista).',
    ),
    (
      KipuIcono.estrella,
      'Configura tu año',
      'En Configuración › Académica pon las fechas del año y de los periodos, '
          'y elige tu escala de notas.',
    ),
    (
      KipuIcono.asistencia,
      'Asistencia',
      'Toca a cada estudiante para marcar presente, tarde o falta. Desde ahí '
          'descargas el PDF o Excel del mes o del periodo.',
    ),
    (
      KipuIcono.notas,
      'Registro y evaluación',
      'Abre un curso para poner notas. Con el botón + agregas columnas a mano, '
          'con instrumento, de asistencia, participación o promedios.',
    ),
    (
      KipuIcono.horario,
      'Horario y planificación',
      'Arma tu horario por colegio y planifica unidades y sesiones; el '
          'Inicio te muestra tu próxima clase.',
    ),
    (
      KipuIcono.reportes,
      'Reportes',
      'Resumen por curso y periodo, quién necesita apoyo y descargas para '
          'entregar al colegio.',
    ),
    (
      KipuIcono.copia,
      'Tus datos',
      'Kipu guarda todo en este equipo y funciona sin internet. Haz copias en '
          'Sincronizar para no perder nada.',
    ),
  ];
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Ayuda'),
      content: SizedBox(
        width: 460,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final (icono, titulo, texto) in temas)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KipuIcon(icono, size: 24, color: KipuColores.morado),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            texto,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.35,
                              color: KipuColores.gris,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}
