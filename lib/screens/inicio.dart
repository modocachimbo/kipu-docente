import 'dart:async';
import 'dart:math';

import 'package:file_picker/file_picker.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/academico.dart';
import '../data/colores_notas.dart';
import '../data/cuenta.dart' show Plan, cobrosActivos, CuentaDb;
import '../data/registro.dart' show RegistroDb, tituloNombre;
import '../data/reportes.dart';
import '../data/database.dart';
import '../data/demo.dart';
import '../data/frases.dart';
import '../data/diario_db.dart' show colorTipoEvento, nombreTipoEvento;
import '../main.dart';
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/para_hoy.dart';
import '../widgets/ventana.dart';
import 'apoyo_exportar.dart';
import 'asistencia.dart' show abrirAsistencia, estadosAsistencia, fechaClave;
import 'cuenta.dart' show abrirMenuCuenta;
import 'cursos.dart' show colorColegio, confirmar;
import 'diario.dart' show editarEvento;
import 'ficha_estudiante.dart' show abrirFicha;
import 'estudiantes.dart' show AvatarEstudiante;
import 'registro.dart' show RegistroCurso;
import 'shell.dart' show irASeccion;

/// Sube cuando se vuelve de una pantalla abierta desde Inicio, para que
/// los niveles y «Necesitan apoyo» se calculen con las notas nuevas.
final _alVolver = ValueNotifier(0);

/// Los datos de ejemplo reemplazan todo lo registrado: siempre se pregunta.
Future<void> _verEjemplo(BuildContext context) async {
  if (await confirmar(
    context,
    '¿Cargar datos de ejemplo?',
    'Se borra todo lo que hayas registrado y se reemplaza por un colegio '
        'de prueba.',
    accion: 'Cargar ejemplo',
  )) {
    await cargarDatosDeEjemplo(db);
  }
}

String _mayuscula(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

/// Lo que comparten «Niveles de logro» y «Necesitan apoyo».
typedef _DatosInicio = ({
  List<DatosCurso> datos,
  List<Riesgo> riesgo,
  List<CursoConColegio> cursos,
  int anio,
});

class _InicioState extends State<Inicio> {
  late Future<_DatosInicio> _carga = _cargar();

  @override
  void initState() {
    super.initState();
    _alVolver.addListener(_recargar);
  }

  @override
  void dispose() {
    _alVolver.removeListener(_recargar);
    super.dispose();
  }

  void _recargar() {
    final nueva = _cargar();
    setState(() {
      _carga = nueva;
    });
  }

  Future<_DatosInicio> _cargar() async {
    final anio = await db.verAnioActivo().first;
    final cfg = await db.verConfigAcademica(anio).first;
    final cursos = await db.verCursos().first;
    // De a uno: cada curso recalcula sus promedios antes de leerlos.
    final datos = [for (final c in cursos) await db.datosCurso(c, cfg)];
    final riesgo = [for (final d in datos) ...enRiesgo(d, null, anio)]
      ..sort((a, b) => b.peso.compareTo(a.peso));
    return (datos: datos, riesgo: riesgo, cursos: cursos, anio: anio);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final ancho = c.maxWidth;
            final conColumna = ancho >= 1080;
            final principal = <Widget>[
              _Encabezado(compacto: ancho < 640),
              const SizedBox(height: 20),
              const _Saludo(),
              const SizedBox(height: 18),
              const _PrimerosPasos(),
              // En celular, lo primero que se busca en el aula: la clase.
              if (!conColumna) ...[
                const _ClasesDeHoy(),
                const SizedBox(height: 18),
              ],
              const _Contadores(),
              const SizedBox(height: 18),
              _Estadisticas(enFila: ancho >= 760, carga: _carga),
              const SizedBox(height: 18),
              _NecesitanApoyo(carga: _carga),
            ];
            final lateral = <Widget>[
              if (conColumna) ...[
                const _ClasesDeHoy(),
                const SizedBox(height: 16),
              ],
              const MiCalendario(),
            ];
            final relleno = EdgeInsets.fromLTRB(
              ancho < 640 ? 16 : 24,
              20,
              ancho < 640 ? 16 : 24,
              28,
            );
            if (!conColumna) {
              return ListView(
                padding: relleno,
                children: [
                  ...principal,
                  const SizedBox(height: 18),
                  ...lateral,
                ],
              );
            }
            return SingleChildScrollView(
              padding: relleno,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Column(children: principal)),
                  const SizedBox(width: 22),
                  SizedBox(width: 330, child: Column(children: lateral)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Encabezado

class _Encabezado extends StatelessWidget {
  final bool compacto;
  const _Encabezado({required this.compacto});

  @override
  Widget build(BuildContext context) {
    final titulo = TituloSeccion(
      'Inicio',
      KipuIcono.inicio,
      subtitulo: 'Tu enseñanza, bien organizada',
      compacto: compacto,
    );
    final acciones = Row(
      children: [
        const Expanded(child: _Buscador()),
        const SizedBox(width: 12),
        const _Campana(),
        const SizedBox(width: 12),
        const _Avatar(),
      ],
    );
    if (compacto) {
      // Celular: título, campana y foto en una fila; el buscador debajo.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: titulo),
              const _Campana(),
              const SizedBox(width: 10),
              const _Avatar(),
            ],
          ),
          const SizedBox(height: 14),
          const _Buscador(),
        ],
      );
    }
    return Row(
      children: [
        titulo,
        const SizedBox(width: 28),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: acciones,
            ),
          ),
        ),
      ],
    );
  }
}

class _Buscador extends StatelessWidget {
  const _Buscador();

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    return SearchAnchor(
      viewHintText: 'Nombre o apellido del estudiante',
      isFullScreen: ancho < 600,
      viewBackgroundColor: Colors.white,
      viewSurfaceTintColor: Colors.transparent,
      viewElevation: 8,
      viewSide: BorderSide.none,
      dividerColor: const Color(0xFFE7E7EF),
      viewShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ancho < 600 ? 0 : 24),
      ),
      viewConstraints: const BoxConstraints(
        minWidth: 380,
        maxWidth: 560,
        minHeight: 240,
        maxHeight: 520,
      ),
      headerHintStyle: const TextStyle(color: KipuColores.gris, fontSize: 15),
      builder: (context, controller) => _CajaBuscar(onTap: controller.openView),
      suggestionsBuilder: (ctx, controller) async {
        final texto = controller.text.trim();
        if (texto.length < 2) {
          return const [
            _AvisoBuscar(
              icono: KipuIcono.buscar,
              color: Color(0xFF2F7BFF),
              titulo: 'Busca a cualquier estudiante',
              texto:
                  'Escribe al menos 2 letras de su nombre o apellido. Al '
                  'tocarlo se abre su ficha con notas, asistencia y datos.',
            ),
          ];
        }
        final r = await db.buscarEstudiantes(texto);
        if (r.isEmpty) {
          return [
            _AvisoBuscar(
              icono: KipuIcono.estudiantes,
              color: const Color(0xFF8E8E93),
              titulo: 'Sin resultados para «$texto»',
              texto: 'Revisa cómo está escrito o busca por el apellido.',
            ),
          ];
        }
        return [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Text(
              r.length == 1 ? '1 ESTUDIANTE' : '${r.length} ESTUDIANTES',
              style: const TextStyle(
                fontSize: 11.5,
                letterSpacing: .6,
                fontWeight: FontWeight.w600,
                color: KipuColores.gris,
              ),
            ),
          ),
          for (final (e, c) in r)
            _ResultadoEstudiante(
              estudiante: e,
              curso: c,
              onTap: () {
                controller.closeView(null);
                if (c == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Este estudiante ya no tiene curso.'),
                    ),
                  );
                  return;
                }
                _abrirFichaDe(context, e, c);
              },
            ),
        ];
      },
    );
  }
}

/// Abre la ficha del estudiante (la misma del registro) con el periodo en el
/// que se quedó ese curso y el color de su colegio.
Future<void> _abrirFichaDe(
  BuildContext context,
  Estudiante e,
  CursoConColegio c,
) async {
  final anio = await db.verAnioActivo().first;
  final config = await db.verConfigAcademica(anio).first;
  final periodo = await db.periodoRegistro(c.curso.id);
  final colegios = await db.verColegios().first;
  if (!context.mounted) return;
  await abrirFicha(
    context,
    datos: c,
    estudiante: e,
    periodo: periodo,
    periodos: config.periodos,
    color: colorColegio(colegios, c.colegio.id),
  );
  _alVolver.value++;
}

class _CajaBuscar extends StatefulWidget {
  final VoidCallback onTap;
  const _CajaBuscar({required this.onTap});

  @override
  State<_CajaBuscar> createState() => _CajaBuscarState();
}

class _CajaBuscarState extends State<_CajaBuscar> {
  bool _encima = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    onEnter: (_) => setState(() => _encima = true),
    onExit: (_) => setState(() => _encima = false),
    child: GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 52,
        padding: const EdgeInsets.only(left: 8, right: 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: _encima ? KipuColores.morado : Colors.transparent,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: KipuColores.tinta.withValues(alpha: _encima ? .08 : .04),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Cuadrito(KipuIcono.buscar, const Color(0xFF2F7BFF), tam: 36),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Buscar estudiante',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: KipuColores.gris, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _AvisoBuscar extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String titulo;
  final String texto;

  const _AvisoBuscar({
    required this.icono,
    required this.color,
    required this.titulo,
    required this.texto,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
    child: Column(
      children: [
        Cuadrito(icono, color, tam: 52),
        const SizedBox(height: 12),
        Text(
          titulo,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: KipuColores.tinta,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          texto,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: KipuColores.gris),
        ),
      ],
    ),
  );
}

/// Fila de un estudiante encontrado: iniciales en un círculo de color,
/// nombre, curso y colegio, y una flecha que invita a abrir su ficha.
class _ResultadoEstudiante extends StatelessWidget {
  final Estudiante estudiante;
  final CursoConColegio? curso;
  final VoidCallback onTap;

  const _ResultadoEstudiante({
    required this.estudiante,
    required this.curso,
    required this.onTap,
  });

  static const _tonos = [
    Color(0xFF2F7BFF),
    Color(0xFF12C27E),
    Color(0xFFFF9500),
    Color(0xFF14AEEF),
    Color(0xFFFF3B7F),
    Color(0xFF8B5CF6),
    Color(0xFFFF5E3A),
    Color(0xFF00BFA5),
  ];

  @override
  Widget build(BuildContext context) {
    final e = estudiante;
    final c = curso;
    String ini(String t) => t.trim().isEmpty ? '' : t.trim()[0].toUpperCase();
    final iniciales = '${ini(e.nombres)}${ini(e.apellidos)}';
    final color = _tonos[e.id % _tonos.length];
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: degradadoSeccion(color),
              ),
              child: Text(
                iniciales,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${e.apellidos}, ${e.nombres}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: KipuColores.tinta,
                    ),
                  ),
                  if (c != null)
                    Text(
                      '${c.curso.grado} ${c.curso.seccion} · '
                      '${c.curso.nombre} · ${c.colegio.nombre}',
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
            const SizedBox(width: 8),
            const KipuIcon(
              KipuIcono.derecha,
              size: 18,
              color: KipuColores.gris,
            ),
          ],
        ),
      ),
    );
  }
}

class _Campana extends StatelessWidget {
  const _Campana();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Evento>>(
      stream: db.verEventos(fechaClave(DateTime.now())),
      builder: (context, snap) {
        final eventos = snap.data ?? [];
        return BotonCampana(
          cuantos: eventos.length,
          onTap: () => ventanaCentrada(
            context: context,
            ancho: 460,
            builder: (ctx) => SafeArea(
              child: PanelParaHoy(
                eventos: eventos,
                ahora: DateTime.now(),
                onCerrar: () => Navigator.pop(ctx),
                onCalendario: () {
                  Navigator.pop(ctx);
                  irASeccion('Mi diario');
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Campanita del encabezado: círculo blanco con sombra suave, se mece al
/// llegar avisos y muestra cuántos hay en una burbuja roja con borde blanco.
class BotonCampana extends StatefulWidget {
  final int cuantos;
  final VoidCallback onTap;
  const BotonCampana({super.key, required this.cuantos, required this.onTap});

  @override
  State<BotonCampana> createState() => _BotonCampanaState();
}

class _BotonCampanaState extends State<BotonCampana>
    with SingleTickerProviderStateMixin {
  late final _mecer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _encima = false;

  @override
  void initState() {
    super.initState();
    if (widget.cuantos > 0) _mecer.forward();
  }

  @override
  void didUpdateWidget(BotonCampana old) {
    super.didUpdateWidget(old);
    if (widget.cuantos > old.cuantos) _mecer.forward(from: 0);
  }

  @override
  void dispose() {
    _mecer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.cuantos;
    return Tooltip(
      message: n == 0 ? 'Sin avisos para hoy' : 'Avisos de hoy',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _encima = true),
        onExit: (_) => setState(() => _encima = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: _encima ? KipuColores.moradoClaro : Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: KipuColores.tinta.withValues(alpha: .06),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _mecer,
                  builder: (_, hijo) => Transform.rotate(
                    // Se mece 3 veces y se detiene.
                    angle:
                        sin(_mecer.value * pi * 6) * (1 - _mecer.value) * .35,
                    alignment: Alignment.topCenter,
                    child: hijo,
                  ),
                  child: KipuIcon(
                    KipuIcono.campana,
                    size: 24,
                    color: KipuColores.morado,
                  ),
                ),
                if (n > 0)
                  Positioned(
                    top: 2,
                    right: 0,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 22),
                      height: 22,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: degradadoSeccion(const Color(0xFFFF3B4E)),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                      child: Text(
                        n > 9 ? '9+' : '$n',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          height: 1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

// ---------------------------------------------------------------- Saludo

class _Saludo extends StatefulWidget {
  const _Saludo();

  @override
  State<_Saludo> createState() => _SaludoState();
}

class _SaludoState extends State<_Saludo> {
  late final Timer _reloj;
  DateTime _ahora = relojClases();
  DateTime? _cumple;

  @override
  void initState() {
    super.initState();
    db.leerAjuste('cumple').then((c) {
      if (mounted) setState(() => _cumple = DateTime.tryParse(c ?? ''));
    });
    _reloj = Timer.periodic(
      const Duration(seconds: 20),
      (_) => setState(() => _ahora = relojClases()),
    );
  }

  @override
  void dispose() {
    _reloj.cancel();
    super.dispose();
  }

  bool get _esCumple =>
      _cumple != null &&
      _cumple!.month == _ahora.month &&
      _cumple!.day == _ahora.day;

  String get _frase => _esCumple
      ? '¡Feliz cumpleaños! Que tengas un día increíble.'
      : fraseDelDia(_ahora);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: db.verAjuste('genero'),
      builder: (context, genero) => StreamBuilder<String?>(
        stream: db.verAjuste('nombre'),
        builder: (context, nombre) {
          final esProfesora = genero.data == 'profesora';
          final primerNombre = (nombre.data ?? '').split(' ').first;
          return LayoutBuilder(
            builder: (context, c) {
              final chico = c.maxWidth < 560;
              final alto = chico ? 168.0 : 176.0;
              // El personaje se ve de la cintura para arriba, con la cabeza
              // sobresaliendo de la tarjeta.
              final margen = chico ? 44.0 : 60.0;
              final alturaFigura = (alto + margen) * 1.9;
              final figura = alturaFigura * (esProfesora ? 0.37 : 0.33);
              return SizedBox(
                height: alto + margen,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      top: margen,
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(26),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color.lerp(
                                KipuColores.morado,
                                Colors.white,
                                .12,
                              )!,
                              KipuColores.morado,
                              KipuColores.moradoOscuro,
                            ],
                          ),
                        ),
                        // Círculos suaves de adorno, como burbujas de luz.
                        child: Stack(
                          children: [
                            _Burbuja(
                              tam: alto * 1.1,
                              right: -alto * .3,
                              top: -alto * .45,
                              alfa: .10,
                            ),
                            _Burbuja(
                              tam: alto * .7,
                              right: alto * 1.1,
                              bottom: -alto * .42,
                              alfa: .07,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: margen + 16,
                      right: 18,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .22),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const KipuIcon(
                              KipuIcono.calendario,
                              size: 15,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _mayuscula(
                                DateFormat(
                                  chico ? "EEE d MMM" : "EEEE d 'de' MMMM",
                                  'es_PE',
                                ).format(_ahora).replaceAll('.', ''),
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              width: 4,
                              height: 4,
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .6),
                                shape: BoxShape.circle,
                              ),
                            ),
                            Text(
                              DateFormat(
                                'h:mm a',
                                'en_US',
                              ).format(_ahora).toLowerCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: chico ? 0 : 22,
                      top: 0,
                      bottom: 0,
                      width: figura,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          maxHeight: alturaFigura,
                          child: Image.asset(
                            esProfesora
                                ? 'assets/img/profesora.png'
                                : 'assets/img/profesor.png',
                            height: alturaFigura,
                            fit: BoxFit.fitHeight,
                            alignment: Alignment.topCenter,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: (chico ? 0 : 22) + figura + (chico ? 2 : 10),
                      right: 18,
                      bottom: chico ? 22 : 34,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!chico) ...[
                            Text(
                              saludoDeHora(_ahora),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: .8),
                                fontSize: chico ? 12.5 : 14,
                                fontWeight: FontWeight.w600,
                                letterSpacing: .3,
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text:
                                      '${esProfesora ? 'Bienvenida' : 'Bienvenido'}, ',
                                ),
                                TextSpan(
                                  text: 'Prof. $primerNombre',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: chico ? 20 : 28,
                              fontWeight: FontWeight.w500,
                              height: 1.15,
                            ),
                          ),
                          SizedBox(height: chico ? 8 : 10),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: chico ? 0 : 12,
                              vertical: chico ? 0 : 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(
                                alpha: chico ? 0 : .14,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                KipuIcon(
                                  _esCumple
                                      ? KipuIcono.cumple
                                      : KipuIcono.estrella,
                                  size: chico ? 14 : 16,
                                  color: const Color(0xFFFFD45C),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    _frase,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: chico ? 12.5 : 14.5,
                                      fontWeight: FontWeight.w500,
                                      height: 1.2,
                                    ),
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
              );
            },
          );
        },
      ),
    );
  }
}

class _Burbuja extends StatelessWidget {
  final double tam;
  final double? top;
  final double? right;
  final double? bottom;
  final double alfa;
  const _Burbuja({
    required this.tam,
    required this.alfa,
    this.top,
    this.right,
    this.bottom,
  });

  @override
  Widget build(BuildContext context) => Positioned(
    top: top,
    right: right,
    bottom: bottom,
    child: Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: alfa),
      ),
    ),
  );
}

// ------------------------------------------------------------ Primeros pasos

/// Para el docente nuevo: tres pasos para empezar, con su botón. Se esconde
/// sola cuando ya hay estudiantes y horario.
class _PrimerosPasos extends StatelessWidget {
  const _PrimerosPasos();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: db.verResumen(),
      builder: (context, resumen) => StreamBuilder(
        stream: db.verHorario(),
        builder: (context, horario) {
          final r = resumen.data;
          if (r == null || !horario.hasData) return const SizedBox.shrink();
          final pasos = [
            (
              KipuIcono.colegio,
              'Agrega tu colegio y tu curso',
              'Con su grado y sección.',
              r.cursos > 0,
              'Mis cursos',
            ),
            (
              KipuIcono.estudiantes,
              'Agrega a tus estudiantes',
              'Escríbelos o pégalos desde Excel.',
              r.estudiantes > 0,
              'Mis cursos',
            ),
            (
              KipuIcono.horario,
              'Arma tu horario',
              'Kipu te avisará antes de cada clase.',
              horario.data!.isNotEmpty,
              'Horario',
            ),
          ];
          final hechos = pasos.where((p) => p.$4).length;
          if (hechos == pasos.length) return const SizedBox.shrink();
          final siguiente = pasos.indexWhere((p) => !p.$4);
          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: _Tarjeta(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Empieza en 3 pasos',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '$hechos de ${pasos.length}',
                        style: TextStyle(
                          color: KipuColores.morado,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: hechos / pasos.length,
                      minHeight: 6,
                      color: KipuColores.morado,
                      backgroundColor: KipuColores.moradoClaro,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < pasos.length; i++)
                    _Paso(
                      numero: i + 1,
                      icono: pasos[i].$1,
                      titulo: pasos[i].$2,
                      detalle: pasos[i].$3,
                      hecho: pasos[i].$4,
                      actual: i == siguiente,
                      onTap: () => irASeccion(pasos[i].$5),
                    ),
                  if (r.cursos == 0 && r.estudiantes == 0) ...[
                    const Divider(height: 20),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '¿Quieres ver cómo se ve Kipu con datos?',
                            style: TextStyle(
                              color: KipuColores.gris,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _verEjemplo(context),
                          child: const Text('Ver ejemplo'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  final int numero;
  final KipuIcono icono;
  final String titulo;
  final String detalle;
  final bool hecho;
  final bool actual;
  final VoidCallback onTap;

  const _Paso({
    required this.numero,
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.hecho,
    required this.actual,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: hecho ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hecho
                    ? const Color(0xFF2FCB9C)
                    : actual
                    ? KipuColores.morado
                    : KipuColores.moradoClaro,
              ),
              child: Center(
                child: hecho
                    ? const KipuIcon(
                        KipuIcono.check,
                        size: 20,
                        color: Colors.white,
                      )
                    : KipuIcon(
                        icono,
                        size: 20,
                        color: actual ? Colors.white : KipuColores.morado,
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$numero. $titulo',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: hecho ? KipuColores.gris : KipuColores.tinta,
                      decoration: hecho ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(
                    hecho ? 'Listo' : detalle,
                    style: const TextStyle(
                      color: KipuColores.gris,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            if (actual)
              FilledButton(onPressed: onTap, child: const Text('Empezar'))
            else if (!hecho)
              const KipuIcon(
                KipuIcono.flecha,
                size: 18,
                color: KipuColores.gris,
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Contadores

class _Contadores extends StatelessWidget {
  const _Contadores();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: db.verResumen(),
      builder: (context, snap) {
        final r = snap.data;
        final items = [
          (KipuIcono.colegio, r?.colegios ?? 0, 'Colegios'),
          (KipuIcono.cursos, r?.cursos ?? 0, 'Cursos'),
          (KipuIcono.reportes, r?.secciones ?? 0, 'Secciones'),
          (KipuIcono.estudiantes, r?.estudiantes ?? 0, 'Estudiantes'),
        ];
        return LayoutBuilder(
          builder: (context, c) {
            final columnas = c.maxWidth >= 600 ? 4 : 2;
            final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final it in items)
                  SizedBox(
                    width: ancho,
                    child: _Contador(icono: it.$1, numero: it.$2, texto: it.$3),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Tarjeta blanca con el cuadrito de color, como en Telegram. Lleva a
/// Mis cursos.
class _Contador extends StatefulWidget {
  final KipuIcono icono;
  final int numero;
  final String texto;
  const _Contador({
    required this.icono,
    required this.numero,
    required this.texto,
  });

  @override
  State<_Contador> createState() => _ContadorState();
}

class _ContadorState extends State<_Contador> {
  bool _encima = false;

  @override
  Widget build(BuildContext context) {
    final color = colorSeccion(widget.texto.split(' ').first);
    return MouseRegion(
      onEnter: (_) => setState(() => _encima = true),
      onExit: (_) => setState(() => _encima = false),
      child: GestureDetector(
        onTap: () => irASeccion('Mis cursos'),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(14),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _encima ? color.withValues(alpha: .5) : Colors.transparent,
            ),
            boxShadow: [
              BoxShadow(
                color: KipuColores.tinta.withValues(alpha: _encima ? .08 : .04),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [_filaContador(color)],
          ),
        ),
      ),
    );
  }

  Widget _filaContador(Color color) => Row(
    children: [
      Cuadrito(widget.icono, color, tam: 44),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: widget.numero.toDouble()),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Text(
                '${v.round()}',
                style: const TextStyle(
                  fontSize: 24,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: KipuColores.tinta,
                ),
              ),
            ),
            Text(
              widget.texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: KipuColores.gris, fontSize: 12.5),
            ),
          ],
        ),
      ),
    ],
  );
}

// ---------------------------------------------------------------- Estadísticas

/// Título de tarjeta con su cuadrito de color, como en el resto de Inicio.
class _TituloTarjeta extends StatelessWidget {
  final String titulo;
  final KipuIcono icono;
  final Color color;
  final Widget? accion;
  const _TituloTarjeta({
    required this.titulo,
    required this.icono,
    required this.color,
    this.accion,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Cuadrito(icono, color, tam: 34),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          titulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: KipuColores.tinta,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      if (accion != null) ...[const SizedBox(width: 8), accion!],
    ],
  );
}

class _Tarjeta extends StatelessWidget {
  final Widget child;
  const _Tarjeta({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
    ),
    child: child,
  );
}

class _Filtro<T> extends StatelessWidget {
  final T valor;
  final Map<T, String> opciones;
  final ValueChanged<T> onCambio;
  final Color? color;
  const _Filtro({
    required this.valor,
    required this.opciones,
    required this.onCambio,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      initialValue: valor,
      onSelected: onCambio,
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: const Color(0x331F1B2E),
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 180, maxHeight: 360),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      itemBuilder: (_) => [
        for (final o in opciones.entries)
          PopupMenuItem(
            value: o.key,
            height: 44,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    o.value,
                    style: TextStyle(
                      color: KipuColores.tinta,
                      fontWeight: o.key == valor
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
                if (o.key == valor)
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
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        decoration: BoxDecoration(
          color: (color ?? KipuColores.morado).withValues(alpha: .1),
          borderRadius: BorderRadius.circular(20),
        ),
        constraints: const BoxConstraints(maxWidth: 170, minHeight: 34),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                opciones[valor] ?? '',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color ?? KipuColores.morado,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 2),
            KipuIcon(
              KipuIcono.abajo,
              size: 18,
              color: color ?? KipuColores.morado,
            ),
          ],
        ),
      ),
    );
  }
}

class _Estadisticas extends StatelessWidget {
  final bool enFila;
  final Future<_DatosInicio> carga;
  const _Estadisticas({required this.enFila, required this.carga});

  @override
  Widget build(BuildContext context) {
    if (enFila) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _EstadisticaDona(carga: carga)),
            const SizedBox(width: 18),
            const Expanded(child: _AsistenciaSemana()),
          ],
        ),
      );
    }
    return Column(
      children: [
        _EstadisticaDona(carga: carga),
        const SizedBox(height: 18),
        const _AsistenciaSemana(),
      ],
    );
  }
}

/// Tarjeta sin datos todavía: qué falta y un botón que lleva a hacerlo.
class _SinDatos extends StatelessWidget {
  final String texto;
  final KipuIcono icono;
  final String accion;
  final String seccion;
  final Color color;
  const _SinDatos({
    required this.texto,
    required this.icono,
    required this.accion,
    required this.seccion,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Center(
      child: Column(
        children: [
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(color: KipuColores.gris),
          ),
          const SizedBox(height: 12),
          _BotonSuave(
            texto: accion,
            icono: icono,
            color: color,
            onTap: () => irASeccion(seccion),
          ),
        ],
      ),
    ),
  );
}

/// Botón con fondo suave del color de su tarjeta.
class _BotonSuave extends StatelessWidget {
  final String texto;
  final KipuIcono icono;
  final Color color;
  final VoidCallback onTap;

  /// El ícono va después del texto (para «ir a»).
  final bool alFinal;
  const _BotonSuave({
    required this.texto,
    required this.icono,
    required this.color,
    required this.onTap,
    this.alFinal = false,
  });

  @override
  Widget build(BuildContext context) {
    final dibujo = KipuIcon(icono, size: 16, color: color);
    return Material(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!alFinal) ...[dibujo, const SizedBox(width: 6)],
              Text(
                texto,
                style: TextStyle(
                  color: Color.lerp(color, Colors.black, .15),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (alFinal) ...[const SizedBox(width: 4), dibujo],
            ],
          ),
        ),
      ),
    );
  }
}

class _EstadisticaDona extends StatefulWidget {
  final Future<_DatosInicio> carga;
  const _EstadisticaDona({required this.carga});

  @override
  State<_EstadisticaDona> createState() => _EstadisticaDonaState();
}

class _EstadisticaDonaState extends State<_EstadisticaDona> {
  int _curso = 0; // 0 = todos

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_DatosInicio>(
      future: widget.carga,
      builder: (context, snap) {
        final datos = snap.data?.datos ?? const <DatosCurso>[];
        final opciones = <int, String>{
          0: 'Total',
          for (final d in datos)
            d.curso.curso.id:
                '${d.curso.curso.nombre} ${d.curso.curso.grado} '
                '${d.curso.curso.seccion}',
        };
        final curso = opciones.containsKey(_curso) ? _curso : 0;
        // La nota del año de cada estudiante, igual que en Reportes.
        final cuenta = distribucion([
          for (final d in datos)
            if (curso == 0 || d.curso.curso.id == curso)
              ...d.notas(null).values,
        ], _tramosNiveles());
        // Los tramos van de C a AD.
        final n = {
          for (final (i, k) in _niveles.reversed.indexed) k: cuenta[i],
        };
        return _Tarjeta(
          child: Builder(
            builder: (context) {
              final total = n.values.fold(0, (a, b) => a + b);
              // Con la escala AD/A/B/C no hay "aprobados": se muestra la parte
              // que alcanzó el logro esperado o destacado.
              final enLogro = (n['AD'] ?? 0) + (n['A'] ?? 0);
              final pct = total == 0 ? 0 : (enLogro * 100 / total).round();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TituloTarjeta(
                    titulo: 'Niveles de logro',
                    icono: KipuIcono.diana,
                    color: colorSeccion('Evaluación'),
                    accion: _Filtro<int>(
                      valor: curso,
                      opciones: opciones,
                      color: colorSeccion('Evaluación'),
                      onCambio: (v) => setState(() => _curso = v),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (!snap.hasData)
                    const SizedBox(height: 124)
                  else if (total == 0)
                    _SinDatos(
                      texto: 'Aún no hay notas registradas.',
                      icono: KipuIcono.notas,
                      accion: 'Poner notas',
                      seccion: 'Mis cursos',
                      color: colorSeccion('Evaluación'),
                    )
                  else
                    Row(
                      children: [
                        SizedBox(
                          width: 124,
                          height: 124,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: const Duration(milliseconds: 800),
                            curve: Curves.easeOutCubic,
                            builder: (context, t, child) => CustomPaint(
                              painter: _Dona(
                                [for (final k in _niveles) (n[k] ?? 0) / total],
                                [for (final k in _niveles) _colorNivel(k)],
                                t,
                              ),
                              child: child,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(
                                          text: '$pct',
                                          style: const TextStyle(
                                            fontSize: 26,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const TextSpan(
                                          text: '%',
                                          style: TextStyle(fontSize: 14),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Text(
                                    'logran lo\nesperado',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      height: 1.2,
                                      color: KipuColores.gris,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            children: [
                              for (final k in _niveles)
                                _FilaNivel(
                                  codigo: k,
                                  nombre: _nombresCortos[k]!,
                                  cantidad: n[k] ?? 0,
                                  total: total,
                                  color: _colorNivel(k),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

const _niveles = ['AD', 'A', 'B', 'C'];
const _nombresCortos = {
  'AD': 'Destacado',
  'A': 'Esperado',
  'B': 'En proceso',
  'C': 'En inicio',
};

/// Los mismos colores que el registro de notas (Configuración › Colores).
Color _colorNivel(String k) =>
    Color(_tramosNiveles()[3 - _niveles.indexOf(k)].color);

/// Los cuatro tramos, de C a AD.
List<TramoColor> _tramosNiveles() {
  final t = coloresNotas.value.tramos;
  return t.length == 4 ? t : ColoresNotas.tramosPorDefecto;
}

class _FilaNivel extends StatelessWidget {
  final String codigo;
  final String nombre;
  final int cantidad;
  final int total;
  final Color color;
  const _FilaNivel({
    required this.codigo,
    required this.nombre,
    required this.cantidad,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final f = total == 0 ? 0.0 : cantidad / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  codigo,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              Text(
                '$cantidad',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  '${(f * 100).round()}%',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12, color: KipuColores.gris),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: f,
              minHeight: 5,
              color: color,
              backgroundColor: color.withValues(alpha: .12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dona con un tramo por nivel; [avance] la dibuja de a pocos al abrir.
class _Dona extends CustomPainter {
  final List<double> partes;
  final List<Color> colores;
  final double avance;
  _Dona(this.partes, this.colores, this.avance);

  @override
  void paint(Canvas canvas, Size size) {
    const grosor = 14.0;
    final arco = (Offset.zero & size).deflate(grosor / 2);
    canvas.drawArc(
      arco,
      0,
      2 * pi,
      false,
      Paint()
        ..color = const Color(0xFFEFEEF6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = grosor,
    );
    var inicio = -pi / 2;
    const hueco = 0.29;
    for (var i = 0; i < partes.length; i++) {
      final barrido = 2 * pi * partes[i] * avance;
      if (barrido > hueco + .02) {
        canvas.drawArc(
          arco,
          inicio + hueco / 2,
          barrido - hueco,
          false,
          Paint()
            ..color = colores[i]
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = grosor,
        );
      }
      inicio += barrido;
    }
  }

  @override
  bool shouldRepaint(_Dona old) =>
      old.avance != avance || old.partes.toString() != partes.toString();
}

class _AsistenciaSemana extends StatelessWidget {
  const _AsistenciaSemana();

  @override
  Widget build(BuildContext context) {
    final hoy = DateUtils.dateOnly(relojClases());
    final lunes = hoy.subtract(Duration(days: hoy.weekday - 1));
    final dias = [for (var i = 0; i < 5; i++) lunes.add(Duration(days: i))];
    // Si la semana actual aún no tiene registros, se muestra la anterior.
    return StreamBuilder<Map<String, Map<String, int>>>(
      stream: db.verAsistenciaRango(
        fechaClave(lunes.subtract(const Duration(days: 7))),
        fechaClave(dias.last),
      ),
      builder: (context, snap) {
        final datos = snap.data ?? {};
        var semana = dias;
        if (!dias.any((d) => datos.containsKey(fechaClave(d)))) {
          semana = [for (final d in dias) d.subtract(const Duration(days: 7))];
        }
        final porDia = [for (final d in semana) datos[fechaClave(d)] ?? {}];
        int suma(String e) => porDia.fold(0, (a, m) => a + (m[e] ?? 0));
        final total = ['P', 'T', 'F', 'J'].fold(0, (a, e) => a + suma(e));
        const letras = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie'];
        return _Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _TituloTarjeta(
                titulo: 'Asistencia semanal',
                icono: KipuIcono.asistencia,
                color: colorSeccion('Asistencia'),
                accion: total == 0
                    ? null
                    : _PastillaClase(
                        '${(suma('P') * 100 / total).round()}% presentes',
                        colorSeccion('Asistencia'),
                      ),
              ),
              const SizedBox(height: 16),
              if (total == 0)
                _SinDatos(
                  texto: 'Aún no hay asistencia esta semana.',
                  icono: KipuIcono.asistencia,
                  accion: 'Pasar lista',
                  seccion: 'Asistencia',
                  color: colorSeccion('Asistencia'),
                )
              else ...[
                SizedBox(
                  height: 140,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < 5; i++)
                        Expanded(
                          child: _BarraDia(
                            letra: letras[i],
                            conteo: porDia[i],
                            esHoy: semana[i] == hoy,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in estadosAsistencia)
                      Container(
                        padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
                        decoration: BoxDecoration(
                          color: e.color.withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: e.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${suma(e.codigo)} ',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: KipuColores.tinta,
                                    ),
                                  ),
                                  TextSpan(
                                    text:
                                        '${e.nombre.toLowerCase()}${suma(e.codigo) == 1 ? '' : 's'}',
                                  ),
                                ],
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: KipuColores.gris,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _BarraDia extends StatelessWidget {
  final String letra;
  final Map<String, int> conteo;
  final bool esHoy;
  const _BarraDia({
    required this.letra,
    required this.conteo,
    required this.esHoy,
  });

  @override
  Widget build(BuildContext context) {
    final total = conteo.values.fold(0, (a, b) => a + b);
    final pct = total == 0 ? 0.0 : (conteo['P'] ?? 0) / total;
    final color = pct >= .85
        ? estadosAsistencia[0].color
        : pct >= .7
        ? estadosAsistencia[1].color
        : estadosAsistencia[2].color;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          total == 0 ? '–' : '${(pct * 100).round()}%',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: total == 0 ? KipuColores.gris : color,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          width: 30,
          height: 84,
          alignment: Alignment.bottomCenter,
          decoration: BoxDecoration(
            color: const Color(0xFFF1F0F7),
            borderRadius: BorderRadius.circular(10),
            border: esHoy && total == 0
                ? Border.all(color: KipuColores.morado.withValues(alpha: .35))
                : null,
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: pct),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, v, child) =>
                FractionallySizedBox(heightFactor: v, child: child),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                // Verde si casi todos vinieron, ámbar o rojo si faltaron más.
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [color, Color.lerp(color, Colors.white, .25)!],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: esHoy ? KipuColores.morado : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            letra,
            style: TextStyle(
              fontSize: 12,
              fontWeight: esHoy ? FontWeight.w700 : FontWeight.w500,
              color: esHoy ? Colors.white : KipuColores.gris,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Necesitan apoyo

/// Estudiantes que necesitan apoyo en el año, con los mismos criterios de
/// Reportes. Muestra los más urgentes y descarga el PDF por colegio, grado
/// y sección.
class _NecesitanApoyo extends StatelessWidget {
  final Future<_DatosInicio> carga;
  const _NecesitanApoyo({required this.carga});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_DatosInicio>(
      future: carga,
      builder: (context, snap) {
        final d = snap.data;
        if (d == null) return const SizedBox.shrink();
        final (:riesgo, :cursos, :anio, datos: _) = d;
        final lista = riesgo;
        if (cursos.every((c) => c.totalEstudiantes == 0)) {
          return const SizedBox.shrink();
        }
        final color = colorSeccion('Estudiantes');
        return _Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TituloTarjeta(
                titulo: 'Necesitan apoyo',
                icono: KipuIcono.aviso,
                color: color,
                accion: _BotonSuave(
                  texto: 'PDF',
                  icono: KipuIcono.descargar,
                  color: color,
                  onTap: () => _descargarApoyo(context, lista, cursos, anio),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 46),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: lista.isEmpty
                            ? 'Nadie por ahora. '
                            : '${lista.length} '
                                  '${lista.length == 1 ? 'estudiante' : 'estudiantes'}'
                                  ' en el año. ',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: KipuColores.tinta,
                        ),
                      ),
                      const TextSpan(text: 'Por notas, faltas o conducta.'),
                    ],
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: KipuColores.gris,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (lista.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F6FA),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    children: [
                      KipuIcon(
                        KipuIcono.sonrisa,
                        size: 26,
                        color: Color(0xFF12C27E),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '¡Todos van bien! Nadie tiene notas desaprobadas '
                          'ni muchas faltas.',
                          style: TextStyle(color: KipuColores.tinta),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Material(
                  clipBehavior: Clip.antiAlias,
                  color: const Color(0xFFF6F6FA),
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    children: [
                      for (var i = 0; i < lista.length && i < 5; i++) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            thickness: 1,
                            indent: 66,
                            color: Color(0xFFE7E7EF),
                          ),
                        _FilaApoyo(riesgo: lista[i]),
                      ],
                    ],
                  ),
                ),
              if (lista.length > 5)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => irASeccion('Reportes'),
                    style: TextButton.styleFrom(foregroundColor: color),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Ver los ${lista.length} en Reportes',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(width: 4),
                        const KipuIcon(KipuIcono.derecha, size: 16),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FilaApoyo extends StatelessWidget {
  final Riesgo riesgo;
  const _FilaApoyo({required this.riesgo});

  Color _colorMotivo(String m) => m.startsWith('Promedio')
      ? const Color(0xFFE5484D)
      : m.startsWith('Bajó')
      ? const Color(0xFFF08A24)
      : m.contains('faltas')
      ? const Color(0xFFC13BD9)
      : const Color(0xFF8B5CF6);

  @override
  Widget build(BuildContext context) {
    final e = riesgo.estudiante;
    final c = riesgo.curso.curso;
    final (prioridad, colorP) = prioridadApoyo(riesgo.peso);
    return InkWell(
      onTap: () => _abrirFichaDe(context, e, c),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            AvatarEstudiante(e, tam: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${tituloNombre(e.apellidos)}, ${tituloNombre(e.nombres)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: KipuColores.tinta,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${c.curso.nombre} · ${c.curso.grado} ${c.curso.seccion} · ${c.colegio.nombre}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: KipuColores.gris,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      for (final m in riesgo.motivos)
                        _Motivo(m, _colorMotivo(m)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _PastillaClase(prioridad, colorP),
          ],
        ),
      ),
    );
  }
}

class _Motivo extends StatelessWidget {
  final String texto;
  final Color color;
  const _Motivo(this.texto, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      texto,
      style: TextStyle(
        color: color,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// Ventana para elegir colegio, grado y sección y descargar el PDF.
Future<void> _descargarApoyo(
  BuildContext context,
  List<Riesgo> lista,
  List<CursoConColegio> cursos,
  int anio,
) async {
  final r = await ventanaCentrada<(List<Riesgo>, String)>(
    context: context,
    ancho: 440,
    builder: (_) => _FiltroApoyo(lista: lista, cursos: cursos),
  );
  if (r == null) return;
  final (elegidos, filtro) = r;
  final docente = await db.leerAjuste('nombre') ?? '';
  final bytes = await pdfApoyo(
    lista: elegidos,
    filtro: filtro,
    docente: docente,
    anio: anio,
    firma: await db.leerFirmaDocente(),
  );
  final nombre = filtro
      .replaceAll('·', '')
      .replaceAll(RegExp(r'[^A-Za-zÁÉÍÓÚáéíóúÑñ0-9 ]'), '')
      .trim()
      .replaceAll(RegExp(r'\s+'), '-');
  await FilePicker.saveFile(
    fileName: 'Necesitan-apoyo-$nombre.pdf',
    bytes: bytes,
    mimeType: 'application/pdf',
  );
}

class _FiltroApoyo extends StatefulWidget {
  final List<Riesgo> lista;
  final List<CursoConColegio> cursos;
  const _FiltroApoyo({required this.lista, required this.cursos});

  @override
  State<_FiltroApoyo> createState() => _FiltroApoyoState();
}

class _FiltroApoyoState extends State<_FiltroApoyo> {
  int? _colegio;
  String? _grado;
  String? _seccion;

  bool _pasa(CursoConColegio c) =>
      (_colegio == null || c.colegio.id == _colegio) &&
      (_grado == null || c.curso.grado == _grado) &&
      (_seccion == null || c.curso.seccion == _seccion);

  @override
  Widget build(BuildContext context) {
    final color = colorSeccion('Estudiantes');
    final colegios = {
      for (final c in widget.cursos) c.colegio.id: c.colegio.nombre,
    };
    final grados = {
      for (final c in widget.cursos)
        if (_colegio == null || c.colegio.id == _colegio) c.curso.grado,
    }.toList()..sort();
    final secciones = {
      for (final c in widget.cursos)
        if ((_colegio == null || c.colegio.id == _colegio) &&
            (_grado == null || c.curso.grado == _grado))
          c.curso.seccion,
    }.toList()..sort();
    final elegidos = [
      for (final r in widget.lista)
        if (_pasa(r.curso.curso)) r,
    ];
    final filtro = [
      _colegio == null ? 'Todos los colegios' : colegios[_colegio]!,
      if (_grado != null) _grado!,
      if (_seccion != null) 'Sección $_seccion',
    ].join(' · ');
    final en = filtro.replaceFirst('Todos los', 'todos los');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Cuadrito(KipuIcono.descargar, color, tam: 34),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Descargar PDF',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: KipuColores.tinta,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Elige de quiénes. Deja «Todos» para incluir a todos.',
            style: TextStyle(fontSize: 13, color: KipuColores.gris),
          ),
          const SizedBox(height: 14),
          _CampoFiltro<int>(
            etiqueta: 'Colegio',
            valor: _colegio,
            opciones: colegios,
            onCambio: (v) => setState(() {
              _colegio = v;
              _grado = null;
              _seccion = null;
            }),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _CampoFiltro<String>(
                  etiqueta: 'Grado',
                  valor: _grado,
                  opciones: {for (final g in grados) g: g},
                  onCambio: (v) => setState(() {
                    _grado = v;
                    _seccion = null;
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CampoFiltro<String>(
                  etiqueta: 'Sección',
                  valor: _seccion,
                  opciones: {for (final s in secciones) s: s},
                  onCambio: (v) => setState(() => _seccion = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                KipuIcon(KipuIcono.estudiantes, size: 20, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    elegidos.isEmpty
                        ? 'Nadie necesita apoyo en $en.'
                        : '${elegidos.length} '
                              '${elegidos.length == 1 ? 'estudiante' : 'estudiantes'}'
                              ' en $en.',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: KipuColores.tinta,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: elegidos.isEmpty
                      ? null
                      : () => Navigator.pop(context, (elegidos, filtro)),
                  style: FilledButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  icon: const KipuIcon(
                    KipuIcono.descargar,
                    size: 18,
                    color: Colors.white,
                  ),
                  label: const Text(
                    'Descargar',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Lista desplegable con «Todos» como primera opción (valor null).
class _CampoFiltro<T> extends StatelessWidget {
  final String etiqueta;
  final T? valor;
  final Map<T, String> opciones;
  final ValueChanged<T?> onCambio;
  const _CampoFiltro({
    required this.etiqueta,
    required this.valor,
    required this.opciones,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T?>(
    initialValue: valor,
    isExpanded: true,
    borderRadius: BorderRadius.circular(16),
    dropdownColor: Colors.white,
    decoration: InputDecoration(
      labelText: etiqueta,
      filled: true,
      fillColor: const Color(0xFFF6F6FA),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
    items: [
      const DropdownMenuItem(value: null, child: Text('Todos')),
      for (final o in opciones.entries)
        DropdownMenuItem(
          value: o.key,
          child: Text(o.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onCambio,
  );
}

// ---------------------------------------------------------------- Columna derecha

/// Cabecera blanca de las tarjetas de la derecha, con su cuadrito de color.
class _Cabecera extends StatelessWidget {
  final String titulo;
  final KipuIcono icono;
  final Color color;
  final Widget? accion;
  const _Cabecera({
    required this.titulo,
    required this.icono,
    required this.color,
    this.accion,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
    child: Row(
      children: [
        Cuadrito(icono, color, tam: 34),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            titulo,
            style: const TextStyle(
              color: KipuColores.tinta,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        ?accion,
      ],
    ),
  );
}

/// Foto pequeña del docente en el encabezado; al tocarla se edita el perfil.
/// Con un plan pagado activo lleva la insignia de verificado.
class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: db.verAjuste('genero'),
      builder: (context, genero) => StreamBuilder<Plan?>(
        stream: db.verPlan(),
        builder: (context, plan) {
          final p = plan.data;
          return FotoPerfil(
            profesora: genero.data == 'profesora',
            verificado:
                cobrosActivos && p != null && !p.esPrueba && !p.vencido(),
            onTap: () => abrirMenuCuenta(context),
          );
        },
      ),
    );
  }
}

/// Foto del docente con un aro de color; [verificado] añade la insignia azul.
class FotoPerfil extends StatefulWidget {
  final bool profesora;
  final bool verificado;
  final VoidCallback onTap;

  const FotoPerfil({
    super.key,
    required this.profesora,
    required this.verificado,
    required this.onTap,
  });

  @override
  State<FotoPerfil> createState() => _FotoPerfilState();
}

class _FotoPerfilState extends State<FotoPerfil> {
  bool _encima = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.verificado
          ? 'Mi perfil · plan activo'
          : 'Mi perfil y mi plan',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _encima = true),
        onExit: (_) => setState(() => _encima = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _encima ? 1.05 : 1,
            duration: const Duration(milliseconds: 160),
            child: SizedBox(
              width: 52,
              height: 52,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Aro de color, un espacio blanco y la foto.
                  Container(
                    width: 52,
                    height: 52,
                    padding: const EdgeInsets.all(2.5),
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
                      padding: const EdgeInsets.all(2),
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
                            widget.profesora
                                ? 'assets/img/profesora.png'
                                : 'assets/img/profesor.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (widget.verificado)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: degradadoSeccion(const Color(0xFF1D9BF0)),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Center(
                          child: KipuIcon(
                            KipuIcono.check,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hora usada por «Mis clases de hoy» (en las capturas se fija).
DateTime Function() relojClases = DateTime.now;

class _ClasesDeHoy extends StatefulWidget {
  const _ClasesDeHoy();

  @override
  State<_ClasesDeHoy> createState() => _ClasesDeHoyState();
}

class _ClasesDeHoyState extends State<_ClasesDeHoy> {
  late final Timer _reloj;
  late DateTime _ahora = relojClases();
  late var _clases = db.verClasesDelDia(_ahora.weekday);
  late final _colegios = db.verColegios();

  @override
  void initState() {
    super.initState();
    // «Ahora», la barra de avance y «En 5 min» se mueven con la hora.
    _reloj = Timer.periodic(const Duration(seconds: 30), (_) {
      final dia = _ahora.weekday;
      setState(() {
        _ahora = relojClases();
        if (_ahora.weekday != dia) {
          _clases = db.verClasesDelDia(_ahora.weekday);
        }
      });
    });
  }

  @override
  void dispose() {
    _reloj.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ahora = _ahora;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: StreamBuilder<List<(Horario, CursoConColegio)>>(
        stream: _clases,
        builder: (context, snap) {
          final clases = snap.data ?? [];
          final dia = _mayuscula(DateFormat('EEEE', 'es_PE').format(ahora));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Cabecera(
                titulo: 'Mis clases de hoy',
                icono: KipuIcono.horario,
                color: colorSeccion('Horario'),
                accion: clases.isEmpty
                    ? Text(
                        dia,
                        style: const TextStyle(
                          color: KipuColores.gris,
                          fontSize: 13,
                        ),
                      )
                    : _BotonSuave(
                        texto: 'Horario',
                        icono: KipuIcono.derecha,
                        alFinal: true,
                        color: colorSeccion('Horario'),
                        onTap: () => irASeccion('Horario'),
                      ),
              ),
              if (clases.isEmpty)
                _SinClases(ahora: ahora)
              else
                StreamBuilder<List<Colegio>>(
                  stream: _colegios,
                  builder: (context, cols) => Padding(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
                    child: Material(
                      color: const Color(0xFFF6F6FA),
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final (i, (h, c)) in clases.indexed) ...[
                            if (i > 0)
                              const Divider(
                                height: 1,
                                thickness: 1,
                                indent: 14,
                                endIndent: 14,
                                color: Color(0xFFE7E7EF),
                              ),
                            _FilaClase(
                              horario: h,
                              datos: c,
                              ahora: ahora,
                              color: cols.data == null
                                  ? KipuColores.morado
                                  : colorColegio(cols.data!, c.colegio.id),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SinClases extends StatelessWidget {
  final DateTime ahora;
  const _SinClases({required this.ahora});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
    child: Column(
      children: [
        Cuadrito(KipuIcono.sonrisa, const Color(0xFF12C27E), tam: 44),
        const SizedBox(height: 10),
        Text(
          ahora.weekday >= 6
              ? '¡Hoy es fin de semana!'
              : 'Hoy no tienes clases',
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: KipuColores.tinta,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Tus clases salen aquí según tu horario.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => irASeccion('Horario'),
          child: const Text('Ver mi horario'),
        ),
      ],
    ),
  );
}

/// Una clase del día: hora, curso con el color de su colegio y su estado
/// (en curso con barra de avance, por venir con cuánto falta, o terminada)
/// junto con la asistencia: tomada o pendiente.
class _FilaClase extends StatelessWidget {
  final Horario horario;
  final CursoConColegio datos;
  final DateTime ahora;
  final Color color;

  const _FilaClase({
    required this.horario,
    required this.datos,
    required this.ahora,
    required this.color,
  });

  DateTime _a(String hhmm) {
    final p = hhmm.split(':');
    return DateTime(
      ahora.year,
      ahora.month,
      ahora.day,
      int.parse(p[0]),
      int.parse(p[1]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ini = _a(horario.inicio);
    final fin = _a(horario.fin);
    final terminada = !ahora.isBefore(fin);
    final enCurso = !terminada && !ahora.isBefore(ini);
    final avance = enCurso
        ? ahora.difference(ini).inSeconds / fin.difference(ini).inSeconds
        : 0.0;
    final falta = ini.difference(ahora).inMinutes;
    String hora(String t) =>
        DateFormat('h:mm', 'en_US').format(DateFormat('HH:mm').parse(t));
    // Tocar la clase abre su registro de notas.
    return InkWell(
      onTap: () async {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(builder: (_) => RegistroCurso(datos: datos)),
        );
        _alVolver.value++;
      },
      child: Ink(
      color: enCurso ? color.withValues(alpha: .08) : null,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        children: [
          Row(
            children: [
              // Barra del color del colegio.
              Container(
                width: 4,
                height: 38,
                decoration: BoxDecoration(
                  color: terminada ? color.withValues(alpha: .35) : color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 44,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hora(horario.inicio),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: terminada ? KipuColores.gris : KipuColores.tinta,
                      ),
                    ),
                    Text(
                      hora(horario.fin),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: KipuColores.gris,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      datos.curso.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: terminada ? KipuColores.gris : KipuColores.tinta,
                      ),
                    ),
                    Text(
                      '${datos.curso.grado} ${datos.curso.seccion} · '
                      '${datos.colegio.nombre}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: KipuColores.gris,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (enCurso || terminada)
                _EstadoAsistenciaClase(
                  datos: datos,
                  fecha: fechaClave(ahora),
                  enCurso: enCurso,
                )
              else
                _PastillaClase(
                  falta < 60
                      ? 'En $falta min'
                      : falta < 180
                      ? 'En ${falta ~/ 60} h'
                      : 'Más tarde',
                  const Color(0xFF8E8E93),
                ),
            ],
          ),
          if (enCurso) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(width: 14),
                _PastillaClase('Ahora', color, fuerte: true),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: avance.clamp(0.0, 1.0),
                      minHeight: 5,
                      color: color,
                      backgroundColor: color.withValues(alpha: .15),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'quedan ${fin.difference(ahora).inMinutes} min',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: KipuColores.gris,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      ),
    );
  }
}

class _PastillaClase extends StatelessWidget {
  final String texto;
  final Color color;
  final bool fuerte;
  const _PastillaClase(this.texto, this.color, {this.fuerte = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: fuerte ? color : color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: fuerte ? Colors.white : color,
      ),
    ),
  );
}

/// ¿Ya se tomó asistencia hoy en esta clase? Si falta, lleva a tomarla.
class _EstadoAsistenciaClase extends StatelessWidget {
  final CursoConColegio datos;
  final String fecha;
  final bool enCurso;
  const _EstadoAsistenciaClase({
    required this.datos,
    required this.fecha,
    required this.enCurso,
  });

  VoidCallback _abrir(BuildContext context) => () async {
    await abrirAsistencia(context, datos);
    _alVolver.value++;
  };

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<int, String>>(
      stream: db.verAsistencia(datos.curso.id, fecha),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox(width: 30);
        final verde = estadosAsistencia[0].color;
        if (snap.data!.isNotEmpty) {
          return Tooltip(
            message: 'Asistencia tomada · tócala para corregirla',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _abrir(context),
              child: Ink(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  gradient: degradadoSeccion(verde),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: KipuIcon(
                    KipuIcono.check,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          );
        }
        // En curso: botón lleno; terminada sin asistencia: aviso ámbar.
        final tono = enCurso ? KipuColores.morado : const Color(0xFFE8890C);
        return Tooltip(
          message: 'Tomar asistencia',
          child: Material(
            color: enCurso ? tono : tono.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _abrir(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    KipuIcon(
                      KipuIcono.asistencia,
                      size: 14,
                      color: enCurso ? Colors.white : tono,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      enCurso ? 'Tomar' : 'Pendiente',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: enCurso ? Colors.white : tono,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Tarjeta «Mi calendario» de Inicio: semana con flechas, selector de mes en
/// cuadrícula y la agenda del día en un grupo con íconos por tipo.
class MiCalendario extends StatefulWidget {
  const MiCalendario({super.key});

  @override
  State<MiCalendario> createState() => _MiCalendarioState();
}

class _MiCalendarioState extends State<MiCalendario> {
  late DateTime _dia = DateUtils.dateOnly(relojClases());

  DateTime get _domingo => _dia.subtract(Duration(days: _dia.weekday % 7));

  void _moverSemana(int n) =>
      setState(() => _dia = DateUtils.addDaysToDate(_dia, 7 * n));

  Future<void> _elegirMes(Color color) async {
    final hoy = DateUtils.dateOnly(relojClases());
    final r = await ventanaCentrada<DateTime>(
      context: context,
      ancho: 380,
      builder: (_) => _ElegirMes(inicial: _dia, hoy: hoy, color: color),
    );
    if (r == null || !mounted) return;
    setState(
      () => _dia = r.year == hoy.year && r.month == hoy.month
          ? hoy
          : DateTime(r.year, r.month, 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = colorSeccion('Mi diario');
    final ahora = relojClases();
    final hoy = DateUtils.dateOnly(ahora);
    final semana = [
      for (var i = 0; i < 7; i++) DateUtils.addDaysToDate(_domingo, i),
    ];
    const letras = ['D', 'L', 'M', 'M', 'J', 'V', 'S'];
    final mes = _mayuscula(DateFormat('MMMM y', 'es_PE').format(_dia));
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Cabecera(
            titulo: 'Mi calendario',
            icono: KipuIcono.calendario,
            color: color,
            accion: _BotonMes(
              texto: mes,
              color: color,
              onTap: () => _elegirMes(color),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: StreamBuilder<Set<String>>(
              stream: db.verFechasConEventos(
                fechaClave(semana.first),
                fechaClave(semana.last),
              ),
              builder: (context, snap) {
                final conEventos = snap.data ?? {};
                return Row(
                  children: [
                    _Flecha(
                      icono: KipuIcono.izquierda,
                      tooltip: 'Semana anterior',
                      onTap: () => _moverSemana(-1),
                    ),
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: _DiaSemana(
                          letra: letras[i],
                          dia: semana[i],
                          elegido: semana[i] == _dia,
                          esHoy: semana[i] == hoy,
                          conEventos: conEventos.contains(
                            fechaClave(semana[i]),
                          ),
                          color: color,
                          onTap: () => setState(() => _dia = semana[i]),
                        ),
                      ),
                    _Flecha(
                      icono: KipuIcono.derecha,
                      tooltip: 'Semana siguiente',
                      onTap: () => _moverSemana(1),
                    ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: StreamBuilder<List<Evento>>(
              stream: db.verEventos(fechaClave(_dia)),
              builder: (context, snap) {
                final eventos = snap.data ?? [];
                final esHoy = _dia == hoy;
                final cuantos = eventos.length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: _mayuscula(
                                    DateFormat(
                                      "EEEE d 'de' MMMM",
                                      'es_PE',
                                    ).format(_dia),
                                  ),
                                ),
                                if (cuantos > 0)
                                  TextSpan(
                                    text:
                                        '  ·  $cuantos '
                                        '${cuantos == 1 ? 'evento' : 'eventos'}',
                                    style: const TextStyle(
                                      color: KipuColores.gris,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                              ],
                            ),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: KipuColores.tinta,
                            ),
                          ),
                        ),
                        if (esHoy)
                          _PastillaClase('Hoy', color)
                        else
                          _AccionChica(
                            texto: 'Ir a hoy',
                            color: color,
                            onTap: () => setState(() => _dia = hoy),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (eventos.isEmpty)
                      _SinEventos(color: color, dia: _dia)
                    else
                      Material(
                        clipBehavior: Clip.antiAlias,
                        color: const Color(0xFFF6F6FA),
                        borderRadius: BorderRadius.circular(16),
                        child: Column(
                          children: [
                            for (var i = 0; i < eventos.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  thickness: 1,
                                  indent: 62,
                                  color: Color(0xFFE7E7EF),
                                ),
                              _FilaEvento(
                                evento: eventos[i],
                                pasado:
                                    esHoy &&
                                    eventos[i].hora != null &&
                                    eventos[i].hora!.compareTo(
                                          DateFormat('HH:mm').format(ahora),
                                        ) <
                                        0,
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 6),
                    const SizedBox(height: 4),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // Con el día vacío ya hay un botón grande.
                        if (eventos.isEmpty)
                          const SizedBox.shrink()
                        else
                          _BotonSuave(
                            texto: 'Agregar',
                            icono: KipuIcono.agregar,
                            color: color,
                            onTap: () => editarEvento(context, fecha: _dia),
                          ),
                        _BotonSuave(
                          texto: 'Ver calendario',
                          icono: KipuIcono.derecha,
                          alFinal: true,
                          color: color,
                          onTap: () => irASeccion('Mi diario'),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Botón del mes en la cabecera: abre la cuadrícula de meses.
class _BotonMes extends StatelessWidget {
  final String texto;
  final Color color;
  final VoidCallback onTap;
  const _BotonMes({
    required this.texto,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: color.withValues(alpha: .1),
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              texto,
              style: TextStyle(
                color: color,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 2),
            KipuIcon(KipuIcono.abajo, size: 18, color: color),
          ],
        ),
      ),
    ),
  );
}

class _Flecha extends StatelessWidget {
  final KipuIcono icono;
  final String tooltip;
  final VoidCallback onTap;
  const _Flecha({
    required this.icono,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: tooltip,
    constraints: const BoxConstraints(minWidth: 36, minHeight: 48),
    padding: EdgeInsets.zero,
    icon: KipuIcon(icono, size: 20, color: KipuColores.gris),
  );
}

class _DiaSemana extends StatelessWidget {
  final String letra;
  final DateTime dia;
  final bool elegido;
  final bool esHoy;
  final bool conEventos;
  final Color color;
  final VoidCallback onTap;
  const _DiaSemana({
    required this.letra,
    required this.dia,
    required this.elegido,
    required this.esHoy,
    required this.conEventos,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          Text(
            letra,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: esHoy ? color : KipuColores.gris,
            ),
          ),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: elegido ? degradadoSeccion(color) : null,
              border: !elegido && esHoy
                  ? Border.all(color: color, width: 1.6)
                  : null,
              boxShadow: elegido
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: .35),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              '${dia.day}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: elegido || esHoy
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: elegido
                    ? Colors.white
                    : (esHoy ? color : KipuColores.tinta),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: conEventos ? color : Colors.transparent,
            ),
          ),
        ],
      ),
    ),
  );
}

class _AccionChica extends StatelessWidget {
  final String texto;
  final Color color;
  final VoidCallback onTap;
  const _AccionChica({
    required this.texto,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: .5)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    ),
  );
}

class _SinEventos extends StatelessWidget {
  final Color color;
  final DateTime dia;
  const _SinEventos({required this.color, required this.dia});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
    decoration: BoxDecoration(
      color: const Color(0xFFF6F6FA),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .12),
            shape: BoxShape.circle,
          ),
          child: KipuIcon(KipuIcono.calendario, size: 24, color: color),
        ),
        const SizedBox(height: 10),
        const Text(
          'Día libre',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: KipuColores.tinta,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'No tienes eventos ni cumpleaños este día.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: KipuColores.gris),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => editarEvento(context, fecha: dia),
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 42),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(21),
            ),
          ),
          icon: const KipuIcon(
            KipuIcono.agregar,
            size: 18,
            color: Colors.white,
          ),
          label: const Text(
            'Agregar evento',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// Ventana para elegir mes y año en una cuadrícula.
class _ElegirMes extends StatefulWidget {
  final DateTime inicial;
  final DateTime hoy;
  final Color color;
  const _ElegirMes({
    required this.inicial,
    required this.hoy,
    required this.color,
  });

  @override
  State<_ElegirMes> createState() => _ElegirMesState();
}

class _ElegirMesState extends State<_ElegirMes> {
  late int _anio = widget.inicial.year;

  @override
  Widget build(BuildContext context) {
    final color = widget.color;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Cuadrito(KipuIcono.calendario, color, tam: 34),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Elige el mes',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: KipuColores.tinta,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF6F6FA),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _Flecha(
                  icono: KipuIcono.izquierda,
                  tooltip: 'Año anterior',
                  onTap: () => setState(() => _anio--),
                ),
                Expanded(
                  child: Text(
                    '$_anio',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: KipuColores.tinta,
                    ),
                  ),
                ),
                _Flecha(
                  icono: KipuIcono.derecha,
                  tooltip: 'Año siguiente',
                  onTap: () => setState(() => _anio++),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.3,
            children: [
              for (var m = 1; m <= 12; m++)
                _CeldaMes(
                  texto: _mayuscula(
                    DateFormat(
                      'MMM',
                      'es_PE',
                    ).format(DateTime(2000, m)).substring(0, 3),
                  ),
                  elegido:
                      _anio == widget.inicial.year && m == widget.inicial.month,
                  actual: _anio == widget.hoy.year && m == widget.hoy.month,
                  color: color,
                  onTap: () => Navigator.pop(context, DateTime(_anio, m)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context, widget.hoy),
                style: TextButton.styleFrom(foregroundColor: color),
                child: const Text(
                  'Ir a hoy',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(foregroundColor: KipuColores.gris),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CeldaMes extends StatelessWidget {
  final String texto;
  final bool elegido;
  final bool actual;
  final Color color;
  final VoidCallback onTap;
  const _CeldaMes({
    required this.texto,
    required this.elegido,
    required this.actual,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: elegido ? degradadoSeccion(color) : null,
        color: elegido ? null : const Color(0xFFF6F6FA),
        border: !elegido && actual
            ? Border.all(color: color, width: 1.6)
            : null,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: elegido ? Colors.white : (actual ? color : KipuColores.tinta),
        ),
      ),
    ),
  );
}

/// Un evento del día: ícono del tipo, título, detalle y la hora a la derecha.
class _FilaEvento extends StatelessWidget {
  final Evento evento;
  final bool pasado;
  const _FilaEvento({required this.evento, this.pasado = false});

  @override
  Widget build(BuildContext context) {
    final color = Color(colorTipoEvento(evento.tipo));
    final cumple = evento.tipo == 'cumple';
    final titulo = cumple ? _nombrePropio(evento.titulo) : evento.titulo;
    final sub = [
      nombreTipoEvento(evento.tipo),
      if (evento.etiqueta != null) evento.etiqueta!,
    ].join(' · ');
    final hora = evento.hora == null
        ? 'Todo el día'
        : DateFormat(
            'h:mm a',
            'en_US',
          ).format(DateFormat('HH:mm').parse(evento.hora!)).toLowerCase();
    return Opacity(
      opacity: pasado ? .5 : 1,
      // Los cumpleaños salen de la ficha: aquí no se editan.
      child: InkWell(
        onTap: cumple ? null : () => editarEvento(context, evento: evento),
        child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            Cuadrito(iconoTipoEvento(evento.tipo), color, tam: 36),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: KipuColores.tinta,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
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
            const SizedBox(width: 10),
            if (cumple && evento.hora == null)
              _PastillaClase('Cumple', color)
            else
              _PastillaClase(
                hora,
                evento.hora == null ? KipuColores.gris : color,
              ),
          ],
        ),
      ),
      ),
    );
  }
}

/// «FERNÁNDEZ Rodrigo» → «Fernández Rodrigo».
String _nombrePropio(String s) => s
    .split(' ')
    .map(
      (w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1).toLowerCase(),
    )
    .join(' ');
