import 'dart:async' show Timer;
import 'dart:convert' show jsonEncode;
import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';

import '../data/colores_notas.dart';
import '../data/academico.dart';
import '../data/calculo.dart'
    show Calculo, Desglose, Seleccion, TipoCalculo, validarFormula;
import '../data/cneb.dart';
import '../data/columnas.dart';
import '../data/columnas_db.dart';
import '../data/cuenta.dart' show CuentaDb;
import '../data/database.dart';
import '../data/evaluacion_db.dart';
import '../data/instrumentos.dart';
import '../data/modelos_conclusion.dart';
import '../data/paises.dart';
import '../data/registro.dart';
import '../data/planificacion.dart' show capacidadesCneb;
import '../data/refuerzo.dart';
import '../data/registro_cneb.dart';
import '../data/reuniones.dart' show ReunionesDb;
import '../main.dart';
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/descarga.dart';
import '../widgets/dictado.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/selector_color.dart' show KipuSegmentos;
import '../widgets/ventana.dart';
import 'asistencia.dart';
import 'cursos.dart' show colorColegio, confirmar;
import 'estudiantes.dart';
import 'calculo_form.dart' show EditorCalculo, mostrarDesglose;
import 'evaluacion.dart' show iconoDe, PantallaEvaluacion;
import 'diario_estudiantes.dart' show avisarFamilias, avisarTrabajo;
import 'ficha_estudiante.dart' show abrirFicha;
import 'instrumento_editor.dart' show evaluarConInstrumento;
import 'refuerzo_exportar.dart';
import 'registro_cneb_exportar.dart';
import 'registro_exportar.dart';
import 'shell.dart' show MenuCajon;

part 'refuerzo.dart';
part 'registro_cneb.dart';

const _rojo = Color(0xFFC2334A);
const _verde = Color(0xFF0E7A5F);
const _linea = Color(0xFFEDEEF5);

/// Registro auxiliar libre de un curso: estudiantes con nombres fijos a la
/// izquierda y columnas que el docente crea en el orden que quiera.
class RegistroCurso extends StatefulWidget {
  final CursoConColegio datos;
  const RegistroCurso({super.key, required this.datos});

  @override
  State<RegistroCurso> createState() => _RegistroCursoState();
}

class _RegistroCursoState extends State<RegistroCurso> {
  int get _cursoId => widget.datos.curso.id;
  final _hoy = claveFecha(DateTime.now());
  int _periodo = 1;
  String _buscar = '';
  final _campoBuscar = TextEditingController();

  late final _colegios = db.verColegios();
  late final _estudiantes = db.verEstudiantes(_cursoId);
  late final _colores = db.verColoresRegistro(_cursoId);
  late final _grupos = db.verGruposEquipos(_cursoId);
  late final _conducta = db.verConductaDelDia(_cursoId, _hoy);
  late final _asistencia = db.verAsistencia(_cursoId, _hoy);
  late final _config = db.verAnioActivo().asyncExpand(db.verConfigAcademica);
  late final _instrumentos = db.verInstrumentosDeColumnas();
  late final _gestion = db.verGestion(widget.datos.colegio.id);
  late final _configsCol = db.verConfigsColumnas();
  late final _comentarios = db.verComentariosNotas();
  late final _modelo = db.verModeloRegistro(_cursoId);
  late final _logros = db.verLogrosAnio(_cursoId);
  late Stream<PorCompetencia> _conclusiones;

  /// Equivalencias y tramos del docente, para sugerir el nivel de logro.
  Map<String, List<double>> _equivalencias = const {};
  Map<String, List<double>> _tramos = const {};
  String _escalasLeidas = '';

  Future<void> _leerConversion(Iterable<Escala> escalas) async {
    final eq = <String, List<double>>{}, tr = <String, List<double>>{};
    for (final e in escalas) {
      eq[e.id] = await db.leerEquivalencias(e);
      if (!e.numerica) tr[e.id] = await db.leerTramos(e);
    }
    if (!mounted) return;
    setState(() {
      _equivalencias = eq;
      _tramos = tr;
    });
  }

  /// Lo último que se usó para recalcular asistencia y participación; si
  /// cambia (otro periodo, nuevas marcas de hoy…), se vuelve a calcular.
  String _firmaAuto = '';
  late Stream<List<RegistroColumna>> _columnas;
  late Stream<Map<int, Map<int, String>>> _notas;

  @override
  void initState() {
    super.initState();
    _abrirPeriodo(1);
    db.periodoRegistro(_cursoId).then((p) {
      if (mounted && p != _periodo) setState(() => _abrirPeriodo(p));
    });
  }

  @override
  void dispose() {
    _campoBuscar.dispose();
    super.dispose();
  }

  void _limpiarBusqueda() {
    _campoBuscar.clear();
    setState(() => _buscar = '');
  }

  void _abrirPeriodo(int p) {
    _periodo = p;
    _columnas = db.verColumnas(_cursoId, p);
    _notas = db.verNotasRegistro(_cursoId, p);
    _conclusiones = db.verConclusiones(_cursoId, p);
  }

  void _cambiarPeriodo(int p) {
    setState(() => _abrirPeriodo(p));
    db.guardarPeriodoRegistro(_cursoId, p);
  }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width >= 900;
    return _Escucha<List<Colegio>>(
      _colegios,
      (colegios) => _Escucha<Map<String, dynamic>?>(_colores, (propios) {
        var colores = ColoresRegistro.delColegio(
          colegios == null
              ? KipuColores.morado
              : colorColegio(colegios, widget.datos.colegio.id),
        );
        if (propios != null) colores = colores.con(propios);
        return _Escucha<ConfigAcademica>(
          _config,
          (config) => _Escucha<List<Estudiante>>(
            _estudiantes,
            (estudiantes) => _Escucha<List<RegistroColumna>>(
              _columnas,
              (columnas) => _Escucha<Map<int, Map<int, String>>>(
                _notas,
                (notas) => _Escucha<Map<int, (int, int)>>(
                  _conducta,
                  (conducta) => _Escucha<List<GrupoEquipos>>(
                    _grupos,
                    (grupos) => _Escucha<Map<int, String>>(
                      _asistencia,
                      (asistencia) => _Escucha<Map<int, Instrumento>>(
                        _instrumentos,
                        (instrumentos) => _Escucha<String>(
                        _gestion,
                        (gestion) => _Escucha<Map<int, ConfigColumna>>(
                        _configsCol,
                        (configs) => _Escucha<Map<int, Map<int, String>>>(
                        _comentarios,
                        (comentarios) => _Escucha<ModeloRegistro>(
                        _modelo,
                        (modelo) => _Escucha<Map<int, PorCompetencia>>(
                        _logros,
                        (logros) => _Escucha<PorCompetencia>(
                        _conclusiones,
                        (conclusiones) => _pantalla(
                        context,
                        modelo: modelo ?? const ModeloRegistro(),
                        logrosAnio: logros ?? const {},
                        conclusiones: conclusiones ?? const {},
                        comentarios: comentarios ?? const {},
                        configs: configs ?? const {},
                        gestion: gestion ?? gestionPublica,
                        instrumentos: instrumentos ?? const {},
                        ancho: ancho,
                        colores: colores,
                        config: config,
                        estudiantes: estudiantes,
                        columnas: columnas ?? const [],
                        notas: notas ?? const {},
                        conducta: conducta ?? const {},
                        grupos: grupos ?? const [],
                        asistencia: asistencia ?? const {},
                      ),
                      ),
                      ),
                      ),
                      ),
                      ),
                      ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _pantalla(
    BuildContext context, {
    required bool ancho,
    required ColoresRegistro colores,
    required ConfigAcademica? config,
    required List<Estudiante>? estudiantes,
    required List<RegistroColumna> columnas,
    required Map<int, Map<int, String>> notas,
    required Map<int, (int, int)> conducta,
    required List<GrupoEquipos> grupos,
    required Map<int, String> asistencia,
    required Map<int, Instrumento> instrumentos,
    required String gestion,
    required Map<int, ConfigColumna> configs,
    required Map<int, Map<int, String>> comentarios,
    required ModeloRegistro modelo,
    required Map<int, PorCompetencia> logrosAnio,
    required PorCompetencia conclusiones,
  }) {
    final cur = widget.datos.curso;
    final periodos = config?.periodos ?? periodosDe('bimestre');
    final escalas = {for (final e in config?.escalas ?? peru.escalas) e.id: e};
    // En colegios privados se propone la escala de 0 a 20; el docente puede
    // elegir otra en cada columna.
    final escalaDefecto =
        gestion == gestionPrivada && escalas.containsKey('vigesimal')
        ? 'vigesimal'
        : config?.escalaPorDefecto ?? peru.escalas.first.id;
    final delPeriodo =
        (estudiantes ?? const <Estudiante>[])
            .where((e) => estaEnPeriodo(e, _periodo))
            .toList()
          ..sort((a, b) => claveOrden(a).compareTo(claveOrden(b)));
    final buscado = sinTildes(_buscar.trim());
    final lista = buscado.isEmpty
        ? delPeriodo
        : delPeriodo
              .where(
                (e) => sinTildes(
                  '${e.apellidos} ${e.nombres} ${e.apellidos}',
                ).contains(buscado),
              )
              .toList();
    final total = delPeriodo.length;
    String nombrePeriodo(int p) => p >= 1 && p <= periodos.length
        ? periodos[p - 1].nombre
        : '$p.° periodo';
    final presentes = asistencia.values.where((v) => v == 'P' || v == 'T');

    Escala? escalaDe(RegistroColumna c) =>
        tieneEscala(c.tipo) ? escalas[c.escala ?? escalaDefecto] : null;
    // Escala de letras para mostrar «16 · A» en columnas numéricas.
    final letras = escalas.values
        .where((e) => !e.numerica && e.valores.length > 2)
        .firstOrNull;

    // Asistencia y participación se recalculan solas.
    // Las calculadas también: se recalculan cuando cambia cualquier nota.
    final autos = columnas
        .where((c) => esAutomatica(c.tipo) || c.tipo == 'calculada')
        .toList();
    final acad = config;
    if (acad != null && autos.isNotEmpty) {
      final hayCalculadas = autos.any((c) => c.tipo == 'calculada');
      final firma = [
        _periodo,
        for (final c in autos) '${c.id}:${c.escala}:${configs[c.id]?.aTexto()}',
        if (hayCalculadas) identityHashCode(notas),
        asistencia.entries.map((e) => '${e.key}${e.value}').join(),
        conducta.entries.map((e) => '${e.key}${e.value}').join(),
        estudiantes?.length,
      ].join('|');
      if (firma != _firmaAuto) {
        _firmaAuto = firma;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => db.actualizarAutomaticas(
            cursoId: _cursoId,
            periodo: _periodo,
            config: acad,
          ),
        );
      }
    }

    void nuevaColumna([String competencia = '']) => _formColumna(
      context,
      competencias: modelo.cneb ? modelo.lista : const [],
      competencia: competencia,
      cursoId: _cursoId,
      periodo: _periodo,
      escalas: escalas.values.toList(),
      escalaDefecto: escalaDefecto,
      colores: colores,
      columnas: columnas,
      grupos: grupos,
    );

    Future<void> refuerzo([String? abierto]) {
      final notaDe = _notaFinal(columnas, notas, configs, escalaDe);
      final List<GrupoRefuerzo> l;
      final Map<String, Color> tonos;
      final bool hayNotas;
      if (modelo.cneb) {
        final d = _datosCneb(
          columnas: columnas,
          notas: notas,
          configs: configs,
          instrumentos: instrumentos,
          escalas: escalas,
          escalaDe: escalaDe,
          modelo: modelo,
          logrosAnio: logrosAnio,
          conclusiones: conclusiones,
        );
        // Sin nivel puesto vale el que Kipu sugiere con las evidencias.
        String? nivel(Competencia c, Estudiante e) =>
            d.logro(c.id, e) ?? d.sugerir(c.id, e).valor;
        l = gruposPorCompetencia(
          competencias: d.comps,
          codigos: d.codigos,
          nivelEducativo: cur.nivel,
          estudiantes: delPeriodo,
          escala: d.escala,
          nivel: nivel,
        );
        tonos = d.tonos;
        hayNotas = d.comps.any((c) => delPeriodo.any((e) => nivel(c, e) != null));
      } else {
        final evaluaciones = [
          for (final c in columnas)
            if (!esAutomatica(c.tipo) &&
                c.tipo != 'calculada' &&
                configs[c.id]?.recupera == null)
              c,
        ];
        l = gruposPorEvaluacion(
          columnas: evaluaciones,
          estudiantes: delPeriodo,
          escalaDe: escalaDe,
          nota: (c, e) => notaDe(c, e).$1,
        );
        tonos = {
          for (final (i, g) in l.indexed)
            g.id: _tonosComp[i % _tonosComp.length],
        };
        hayNotas = evaluaciones.any((c) => notas[c.id]?.isNotEmpty ?? false);
      }
      return _planRefuerzo(
        context,
        datos: widget.datos,
        periodo: _periodo,
        nombrePeriodo: nombrePeriodo(_periodo),
        grupos: l,
        tonos: tonos,
        porCompetencia: modelo.cneb,
        hayNotas: hayNotas,
        abierto: abierto,
      );
    }

    Future<void> accion(String v) => v == 'refuerzo'
        ? refuerzo()
        : v == 'avisar'
        ? avisarFamilias(context, cursoId: widget.datos.curso.id)
        : _accionRegistro(
      context,
      v,
      datos: widget.datos,
      periodo: _periodo,
      periodos: periodos,
      colores: colores,
      estudiantes: delPeriodo,
      grupos: grupos,
      nuevaColumna: nuevaColumna,
    );

    final cabecera = _Cabecera(
      ancho: ancho,
      titulo: '${cur.nombre} · ${_gradoCorto(cur)}',
      subtitulo:
          '${widget.datos.colegio.nombre} · ${cur.nivel} · $total estudiantes',
      colores: colores,
      periodos: periodos,
      periodo: _periodo.clamp(1, periodos.length),
      onPeriodo: _cambiarPeriodo,
      asistencia: asistencia.isEmpty
          ? 'Hoy · sin pasar'
          : 'Hoy · ${presentes.length} de $total',
      onAsistencia: () => abrirAsistencia(context, widget.datos),
      campoBuscar: _campoBuscar,
      onBuscar: (t) => setState(() => _buscar = t),
      onLimpiar: _limpiarBusqueda,
      sinEstudiantes: total == 0,
      onAccion: accion,
      onDescargar: () => _descargarRegistro(
        context,
        datos: widget.datos,
        periodo: _periodo.clamp(1, periodos.length),
        periodos: periodos,
        estudiantes: estudiantes ?? const [],
        colores: colores,
        escalaDe: escalaDe,
        modelo: modelo,
        escalaLogro: escalas[modelo.escala] ?? escalas.values.first,
      ),
    );

    void verEstudiante(Estudiante e) => abrirFicha(
      context,
      datos: widget.datos,
      estudiante: e,
      periodo: _periodo,
      periodos: periodos,
      color: colores.base,
      escalaDe: escalaDe,
      onAnotar: (e) => anotarConducta(context, e, colores),
    );

    void tocarCelda(Estudiante e, RegistroColumna c) {
      final cfg = configs[c.id] ?? const ConfigColumna();
      void aviso(String t, [SnackBarAction? a]) =>
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(t), action: a));
      if (c.tipo == 'calculada') {
        mostrarDesglose(
          context,
          columna: c,
          estudiante: e,
          escala: escalaDe(c) ?? escalas.values.first,
          cfg: cfg,
          actual: notas[c.id]?[e.id],
          base: colores.calculadas,
        );
        return;
      }
      if (esAutomatica(c.tipo)) {
        aviso(
          c.tipo == 'asistencia'
              ? 'Esta nota se calcula sola con la asistencia del periodo: '
                    'presente y tarde cuentan, la falta baja el % y la '
                    'justificada no cuenta.'
              : 'Esta nota se calcula sola con las participaciones (+) y '
                    '(−) del periodo. Con ${cfg.meta} (+) llega a la nota '
                    'máxima.',
        );
        return;
      }
      if (cfg.bloqueada) {
        aviso(
          'La columna ${c.codigo} está bloqueada.',
          SnackBarAction(
            label: 'Desbloquear',
            onPressed: () => db.guardarConfigColumna(
              c.id,
              cfg.copiar(bloqueada: false),
            ),
          ),
        );
        return;
      }
      final ins = instrumentos[c.id];
      if (ins != null) {
        evaluarConInstrumento(
          context,
          columna: c,
          instrumento: ins,
          escala: escalaDe(c) ?? escalas.values.first,
          estudiantes: lista,
          inicio: lista.indexOf(e),
          equipos: grupoDe(grupos, c)?.equipos ?? const {},
          color: colores.calculadas,
          decimales: cfg.decimales,
          redondeo: cfg.redondeo,
        );
        return;
      }
      // Columnas donde se puede escribir, en el orden de la pantalla:
      // con ◄ ► se pasa de una a otra sin cerrar la hoja.
      final editables = [
        for (final x in [
          ...columnas.where((x) => !x.fijada),
          ...columnas.where((x) => x.fijada),
        ])
          if (x.id == c.id ||
              (x.tipo != 'calculada' &&
                  !esAutomatica(x.tipo) &&
                  instrumentos[x.id] == null &&
                  !(configs[x.id]?.bloqueada ?? false)))
            _ColNota(
              columna: x,
              escala: escalaDe(x) ?? escalas.values.first,
              config: configs[x.id] ?? const ConfigColumna(),
              equipos: grupoDe(grupos, x)?.equipos ?? const {},
              notas: notas[x.id] ?? const {},
            ),
      ];
      _ponerNota(
        context,
        columnas: editables,
        columna: editables.indexWhere((x) => x.columna.id == c.id),
        estudiantes: lista,
        inicio: lista.indexOf(e),
        colores: colores,
      );
    }

    Widget cuerpo;
    if (estudiantes == null) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (delPeriodo.isEmpty) {
      cuerpo = _SinEstudiantes(
        colores: colores,
        periodo: nombrePeriodo(_periodo),
        onAccion: accion,
      );
    } else if (modelo.cneb) {
      cuerpo = _cuerpoCneb(
        context,
        onRefuerzo: refuerzo,
        ancho: ancho,
        lista: lista,
        delPeriodo: delPeriodo,
        columnas: columnas,
        notas: notas,
        conducta: conducta,
        colores: colores,
        escalas: escalas,
        escalaDefecto: escalaDefecto,
        escalaDe: escalaDe,
        letras: letras,
        instrumentos: instrumentos,
        configs: configs,
        comentarios: comentarios,
        grupos: grupos,
        modelo: modelo,
        logrosAnio: logrosAnio,
        periodos: periodos,
        conclusiones: conclusiones,
        nombrePeriodo: nombrePeriodo(_periodo),
        onNueva: nuevaColumna,
        onEstudiante: verEstudiante,
        onCelda: tocarCelda,
      );
    } else {
      cuerpo = _Tabla(
        key: ValueKey(_periodo),
        ancho: ancho,
        estudiantes: lista,
        todos: delPeriodo,
        onLimpiar: _limpiarBusqueda,
        columnas: columnas,
        notas: notas,
        conducta: conducta,
        colores: colores,
        escalaDe: escalaDe,
        instrumentos: instrumentos,
        configs: configs,
        letras: letras,
        comentarios: comentarios,
        onNueva: () => nuevaColumna(),
        onEstudiante: verEstudiante,
        onConducta: (e) => anotarConducta(context, e, colores),
        onColumna: (c) => _menuColumna(
          context,
          c,
          columnas,
          config: configs[c.id] ?? const ConfigColumna(),
          grupos: grupos,
          estudiantes: delPeriodo,
          colores: colores,
          escalas: escalas.values.toList(),
          escalaDefecto: escalaDefecto,
        ),
        onCelda: tocarCelda,
      );
    }

    return Scaffold(
      drawer: const MenuCajon(),
      backgroundColor: KipuColores.fondo,
      floatingActionButton: _BotonMas(
        colores: colores,
        sinEstudiantes: total == 0,
        onAccion: accion,
      ),
      body: SafeArea(
        child: Column(
          children: [
            cabecera,
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  ancho ? 20 : 10,
                  0,
                  ancho ? 20 : 10,
                  ancho ? 20 : 10,
                ),
                child: cuerpo,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Nota que vale en una columna, con la recuperación, y si esta la cambió.
  (String?, bool) Function(RegistroColumna, Estudiante) _notaFinal(
    List<RegistroColumna> columnas,
    Map<int, Map<int, String>> notas,
    Map<int, ConfigColumna> configs,
    Escala? Function(RegistroColumna) escalaDe,
  ) {
    final recuperadaPor = <int, RegistroColumna>{
      for (final x in columnas) ?configs[x.id]?.recupera: x,
    };
    return (RegistroColumna col, Estudiante e) {
      final v = notas[col.id]?[e.id];
      final rec = recuperadaPor[col.id];
      final esc = escalaDe(col);
      if (rec == null || esc == null) return (v, false);
      final ef = notaConRecuperacion(
        v,
        notas[rec.id]?[e.id],
        esc,
        masAlta: configs[rec.id]?.recuperaMasAlta ?? true,
      );
      return (ef, ef != v);
    };
  }

  /// Competencias, evidencias, niveles y sugerencias del periodo.
  _DatosCneb _datosCneb({
    required List<RegistroColumna> columnas,
    required Map<int, Map<int, String>> notas,
    required Map<int, ConfigColumna> configs,
    required Map<int, Instrumento> instrumentos,
    required Map<String, Escala> escalas,
    required Escala? Function(RegistroColumna) escalaDe,
    required ModeloRegistro modelo,
    required Map<int, PorCompetencia> logrosAnio,
    required PorCompetencia conclusiones,
  }) {
    final comps = modelo.lista;
    final salida = escalas[modelo.escala] ?? escalas.values.first;
    final reparto = repartirPorCompetencia(comps, columnas, configs, instrumentos);
    final evidencias = reparto.evidencias;

    final notaDe = _notaFinal(columnas, notas, configs, escalaDe);
    final delPeriodoLogros = logrosAnio[_periodo] ?? const <String, Map<int, String>>{};
    final visibles = modelo.visibles(_periodo, evidencias, delPeriodoLogros);
    final sugeridos = <(String, int), Desglose>{};
    return _DatosCneb(
      modelo: modelo,
      escala: salida,
      comps: visibles,
      codigos: codigosCompetencias(
        modelo.conTransversales(widget.datos.curso.nivel),
      ),
      tonos: _coloresComp(
        modelo.conTransversales(widget.datos.curso.nivel),
      ),
      columnas: evidencias,
      logros: delPeriodoLogros,
      conclusiones: conclusiones,
      sugerir: (comp, e) => sugeridos[(comp, e.id)] ??= sugerirLogro(
        [
          for (final c in evidencias[comp] ?? const <RegistroColumna>[])
            // La nota de recuperación ya cuenta en la columna original.
            if (configs[c.id]?.recupera == null)
              (
                columna: c,
                escala: escalaDe(c) ?? salida,
                valor: notaDe(c, e).$1,
              ),
        ],
        salida,
        equivalencias: _equivalencias,
        tramos: _tramos[salida.id],
      ),
    );
  }

  /// La tabla por competencias del registro CNEB.
  Widget _cuerpoCneb(
    BuildContext context, {
    required bool ancho,
    required List<Estudiante> lista,
    required List<Estudiante> delPeriodo,
    required List<RegistroColumna> columnas,
    required Map<int, Map<int, String>> notas,
    required Map<int, (int, int)> conducta,
    required ColoresRegistro colores,
    required Map<String, Escala> escalas,
    required String escalaDefecto,
    required Escala? Function(RegistroColumna) escalaDe,
    required Escala? letras,
    required Map<int, Instrumento> instrumentos,
    required Map<int, ConfigColumna> configs,
    required Map<int, Map<int, String>> comentarios,
    required List<GrupoEquipos> grupos,
    required ModeloRegistro modelo,
    required Map<int, PorCompetencia> logrosAnio,
    required List<Periodo> periodos,
    required PorCompetencia conclusiones,
    required String nombrePeriodo,
    required ValueChanged<String> onNueva,
    required ValueChanged<String> onRefuerzo,
    required ValueChanged<Estudiante> onEstudiante,
    required void Function(Estudiante, RegistroColumna) onCelda,
  }) {
    final huella = escalas.values.map((e) => jsonEncode(e.aJson())).join();
    if (huella != _escalasLeidas) {
      _escalasLeidas = huella;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _leerConversion(escalas.values),
      );
    }
    final comps = modelo.lista;
    final reparto = repartirPorCompetencia(comps, columnas, configs, instrumentos);
    final notaDe = _notaFinal(columnas, notas, configs, escalaDe);
    final datos = _datosCneb(
      columnas: columnas,
      notas: notas,
      configs: configs,
      instrumentos: instrumentos,
      escalas: escalas,
      escalaDe: escalaDe,
      modelo: modelo,
      logrosAnio: logrosAnio,
      conclusiones: conclusiones,
    );
    final visibles = datos.comps;

    return _TablaCneb(
      key: ValueKey(_periodo),
      ancho: ancho,
      estudiantes: lista,
      todos: delPeriodo,
      datos: datos,
      otras: reparto.otras,
      logrosAnio: logrosAnio,
      compsAnio: [
        for (final x in comps)
          if (visibles.contains(x) ||
              logrosAnio.values.any((l) => l[x.id]?.isNotEmpty ?? false))
            x,
      ],
      periodos: periodos,
      periodo: _periodo,
      nivel: widget.datos.curso.nivel,
      onAgregar: (id) =>
          db.guardarModeloRegistro(_cursoId, modelo.abrir(_periodo, id)),
      onConclusiones: (v) => db.guardarModeloRegistro(
        _cursoId,
        modelo.copiar(conclusiones: v),
      ),
      onPeriodo: _cambiarPeriodo,
      notas: notas,
      conducta: conducta,
      colores: colores,
      escalaDe: escalaDe,
      instrumentos: instrumentos,
      configs: configs,
      notaDe: notaDe,
      letraDe: (col, v) {
        final esc = escalaDe(col);
        if (v == null || esc == null || letras == null || !esc.numerica) {
          return null;
        }
        if (!(configs[col.id]?.mostrarLetra ?? false)) return null;
        return letraDeNumero(v, esc, letras);
      },
      comentarios: comentarios,
      onNueva: onNueva,
      onEstudiante: onEstudiante,
      onConducta: (e) => anotarConducta(context, e, colores),
      onColumna: (c, grupo) => _menuColumna(
        context,
        c,
        columnas,
        config: configs[c.id] ?? const ConfigColumna(),
        grupos: grupos,
        estudiantes: delPeriodo,
        colores: colores,
        escalas: escalas.values.toList(),
        escalaDefecto: escalaDefecto,
        competencias: comps,
        vecinas: grupo,
      ),
      onCelda: onCelda,
      onLogro: (e, comp) => _hoja<void>(
        context,
        _PonerLogro(
          cursoId: _cursoId,
          nivel: widget.datos.curso.nivel,
          periodo: _periodo,
          nombrePeriodo: nombrePeriodo,
          datos: datos,
          comp: comp,
          estudiantes: lista,
          inicio: lista.indexWhere((x) => x.id == e.id),
          notaDe: (c, e) => notaDe(c, e).$1,
          escalaDe: escalaDe,
          configs: configs,
        ),
        ancho: 520,
      ),
      onSalon: (comp) => _conclusionesDelSalon(
        context,
        cursoId: _cursoId,
        nivel: widget.datos.curso.nivel,
        periodo: _periodo,
        nombrePeriodo: nombrePeriodo,
        datos: datos,
        comp: comp,
        estudiantes: delPeriodo,
      ),
      onCompetencia: (comp) => _menuCompetencia(
        context,
        onRefuerzo: () => onRefuerzo(comp.id),
        datos: datos,
        comp: comp,
        periodo: _periodo,
        estudiantes: delPeriodo,
        onEvidencia: () => onNueva(comp.id),
        onSalon: () => _conclusionesDelSalon(
          context,
          cursoId: _cursoId,
          nivel: widget.datos.curso.nivel,
          periodo: _periodo,
          nombrePeriodo: nombrePeriodo,
          datos: datos,
          comp: comp,
          estudiantes: delPeriodo,
        ),
        // Sin notas ni niveles se puede quitar de la pantalla.
        onOcultar:
            (datos.columnas[comp.id]?.isNotEmpty ?? false) ||
                (datos.logros[comp.id]?.isNotEmpty ?? false)
            ? null
            : () => db.guardarModeloRegistro(
                _cursoId,
                modelo.cerrar(_periodo, comp.id),
              ),
      ),
      onModelo: () => _elegirModelo(context, widget.datos, colores),
      onLimpiar: _limpiarBusqueda,
    );
  }
}

/// "3.° año" + "B" → "3.° B".
String _gradoCorto(Curso c) {
  final g = c.grado.split(' ').first;
  return c.seccion == 'Única' ? g : '$g ${c.seccion}';
}

class _Escucha<T> extends StatelessWidget {
  final Stream<T> stream;
  final Widget Function(T? dato) builder;
  const _Escucha(this.stream, this.builder);

  @override
  Widget build(BuildContext context) => StreamBuilder<T>(
    stream: stream,
    builder: (context, snap) => builder(snap.data),
  );
}

// ───────────────────────── Cabecera de la pantalla ─────────────────────────

class _Cabecera extends StatefulWidget {
  final bool ancho;
  final String titulo;
  final String subtitulo;
  final ColoresRegistro colores;
  final List<Periodo> periodos;
  final int periodo;
  final ValueChanged<int> onPeriodo;
  final String asistencia;
  final VoidCallback onAsistencia;
  final TextEditingController campoBuscar;
  final ValueChanged<String> onBuscar;
  final VoidCallback onLimpiar;
  final bool sinEstudiantes;
  final ValueChanged<String> onAccion;
  final VoidCallback onDescargar;

  const _Cabecera({
    required this.ancho,
    required this.titulo,
    required this.subtitulo,
    required this.colores,
    required this.periodos,
    required this.periodo,
    required this.onPeriodo,
    required this.asistencia,
    required this.onAsistencia,
    required this.campoBuscar,
    required this.onBuscar,
    required this.onLimpiar,
    required this.sinEstudiantes,
    required this.onAccion,
    required this.onDescargar,
  });

  @override
  State<_Cabecera> createState() => _CabeceraState();
}

class _CabeceraState extends State<_Cabecera> {
  /// En el celular el buscador se abre con la lupa, sobre el título.
  bool _buscando = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final ancho = w.ancho;
    final color = w.colores.calculadas;
    final menu = _BotonBlanco(
      icono: KipuIcono.menu,
      tooltip: 'Menú',
      onTap: () => Scaffold.of(context).openDrawer(),
    );
    final textos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: ancho ? 12 : 10,
              height: ancho ? 12 : 10,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            SizedBox(width: ancho ? 10 : 8),
            Flexible(
              child: Text(
                w.titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: ancho ? 22 : 17,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
        Text(
          w.subtitulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: ancho ? 13 : 12,
            color: KipuColores.gris,
          ),
        ),
      ],
    );
    final periodos = _Periodos(
      periodos: w.periodos,
      elegido: w.periodo,
      color: color,
      onTap: w.onPeriodo,
      corto: !ancho,
    );
    final buscador = _Buscador(
      campo: w.campoBuscar,
      autofocus: !ancho,
      onBuscar: w.onBuscar,
      onLimpiar: w.onLimpiar,
    );

    if (!ancho) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Column(
          children: [
            Row(
              children: _buscando
                  ? [
                      Expanded(child: buscador),
                      const SizedBox(width: 8),
                      _BotonBlanco(
                        icono: KipuIcono.cerrar,
                        tooltip: 'Cerrar búsqueda',
                        onTap: () {
                          w.onLimpiar();
                          setState(() => _buscando = false);
                        },
                      ),
                    ]
                  : [
                      menu,
                      const SizedBox(width: 10),
                      Expanded(child: textos),
                      if (!w.sinEstudiantes) ...[
                        const SizedBox(width: 8),
                        _BotonBlanco(
                          icono: KipuIcono.buscar,
                          tooltip: 'Buscar estudiante',
                          onTap: () => setState(() => _buscando = true),
                        ),
                      ],
                    ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: periodos,
                  ),
                ),
                const SizedBox(width: 8),
                _BotonBlanco(
                  icono: KipuIcono.asistencia,
                  color: ColorAccion.agregar,
                  tooltip: 'Asistencia · ${w.asistencia}',
                  onTap: w.onAsistencia,
                ),
                const SizedBox(width: 8),
                _BotonBlanco(
                  icono: KipuIcono.descargar,
                  color: ColorAccion.pdf,
                  tooltip: 'Descargar registro',
                  onTap: w.onDescargar,
                ),
              ],
            ),
          ],
        ),
      );
    }

    const hueco = SizedBox(width: 10);
    final asistencia = _BotonTexto(
      icono: KipuIcono.asistencia,
      color: ColorAccion.agregar,
      texto: 'Asistencia',
      detalle: w.asistencia,
      onTap: w.onAsistencia,
    );
    final descargar = _BotonTexto(
      icono: KipuIcono.descargar,
      color: ColorAccion.pdf,
      texto: 'Descargar',
      detalle: 'PDF o Excel',
      onTap: w.onDescargar,
    );
    final acciones = [
      if (!w.sinEstudiantes) ...[
        hueco,
        SizedBox(
          height: 40,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: color,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            onPressed: () => w.onAccion('columna'),
            icon: const KipuIcon(
              KipuIcono.columna,
              color: Colors.white,
              size: 19,
            ),
            label: const Text('Nueva columna'),
          ),
        ),
      ],
    ];
    final titulo = [menu, const SizedBox(width: 14), Expanded(child: textos)];
    // En pantallas medianas no cabe todo en una fila sin cortar el título.
    final unaFila = MediaQuery.sizeOf(context).width >= 1240;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: unaFila
          ? Row(
              children: [
                ...titulo,
                hueco,
                SizedBox(width: 210, child: buscador),
                hueco,
                periodos,
                hueco,
                asistencia,
                hueco,
                descargar,
                ...acciones,
              ],
            )
          : Column(
              children: [
                Row(children: [...titulo, ...acciones]),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: buscador),
                    hueco,
                    periodos,
                    hueco,
                    asistencia,
                    hueco,
                    descargar,
                  ],
                ),
              ],
            ),
    );
  }
}

/// Botón de la barra: cuadro blanco de 40x40. Con [color] lleva Cuadrito.
class _BotonBlanco extends StatelessWidget {
  final KipuIcono icono;
  final Color? color;
  final String tooltip;
  final VoidCallback onTap;
  const _BotonBlanco({
    required this.icono,
    this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: color == null
                ? KipuIcon(icono, size: 20, color: KipuColores.tinta)
                : Cuadrito(icono, color!, tam: 28),
          ),
        ),
      ),
    ),
  );
}

/// Botón blanco de la barra con Cuadrito, texto y detalle.
class _BotonTexto extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String texto;
  final String detalle;
  final VoidCallback onTap;
  const _BotonTexto({
    required this.icono,
    required this.color,
    required this.texto,
    required this.detalle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(13),
    child: InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.only(left: 6, right: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Cuadrito(icono, color, tam: 28),
            const SizedBox(width: 8),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  texto,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  detalle,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.15,
                    color: KipuColores.gris,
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

class _Buscador extends StatelessWidget {
  final TextEditingController campo;
  final bool autofocus;
  final ValueChanged<String> onBuscar;
  final VoidCallback onLimpiar;
  const _Buscador({
    required this.campo,
    required this.autofocus,
    required this.onBuscar,
    required this.onLimpiar,
  });

  @override
  Widget build(BuildContext context) {
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide.none,
    );
    return SizedBox(
      height: 40,
      child: TextField(
        controller: campo,
        autofocus: autofocus,
        onChanged: onBuscar,
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Buscar estudiante',
          hintStyle: const TextStyle(color: Color(0xFFA3A1B3), fontSize: 14),
          prefixIcon: const Padding(
            padding: EdgeInsets.only(left: 12, right: 6),
            child: KipuIcon(
              KipuIcono.buscar,
              size: 18,
              color: KipuColores.gris,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(),
          suffixIcon: campo.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Limpiar búsqueda',
                  onPressed: onLimpiar,
                  icon: const KipuIcon(
                    KipuIcono.cerrar,
                    size: 14,
                    color: KipuColores.gris,
                  ),
                ),
          suffixIconConstraints: const BoxConstraints(
            maxWidth: 36,
            maxHeight: 40,
          ),
          contentPadding: EdgeInsets.zero,
          border: borde,
          enabledBorder: borde,
        ),
      ),
    );
  }
}

class _Periodos extends StatelessWidget {
  final List<Periodo> periodos;
  final int elegido;
  final Color color;
  final ValueChanged<int> onTap;
  final bool corto;
  const _Periodos({
    required this.periodos,
    required this.elegido,
    required this.color,
    required this.onTap,
    required this.corto,
  });

  @override
  Widget build(BuildContext context) {
    String nombre(int i) {
      final n = periodos[i - 1].nombre;
      final partes = n.split(' ');
      if (i != elegido) return partes.first;
      if (!corto || partes.length < 2) return n;
      final fin = partes.last;
      return '${partes.first} ${fin.substring(0, min(3, fin.length))}';
    }

    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= periodos.length; i++)
              Tooltip(
                message: periodos[i - 1].nombre,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    height: 34,
                    alignment: Alignment.center,
                    padding: EdgeInsets.symmetric(horizontal: corto ? 11 : 13),
                    decoration: BoxDecoration(
                      color: i == elegido ? color : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      nombre(i),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: i == elegido ? Colors.white : KipuColores.gris,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────── Descargar el registro de notas ───────────────────────

const _rojoPdf = Color(0xFFE0475B);
const _verdeExcel = Color(0xFF1E8E5A);

/// Etiqueta de formato: "PDF" en rojo, "XLSX" en verde.
class _Formato extends StatelessWidget {
  final String texto;
  final Color color;
  const _Formato(this.texto, this.color);

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: Color.lerp(color, Colors.white, .88),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Center(
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: .3,
          color: color,
        ),
      ),
    ),
  );
}

/// Miniatura de una hoja PDF con la tabla del registro.
class _MiniPdf extends StatelessWidget {
  final Color color;
  const _MiniPdf(this.color);

  @override
  Widget build(BuildContext context) {
    Widget fila(Color fondo, Color fin) => Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          Expanded(flex: 3, child: Container(height: 5, color: fondo)),
          for (var i = 0; i < 3; i++) ...[
            const SizedBox(width: 2),
            Expanded(child: Container(height: 5, color: fondo)),
          ],
          const SizedBox(width: 2),
          Expanded(child: Container(height: 5, color: fin)),
        ],
      ),
    );
    final suave = Color.lerp(color, Colors.white, .75)!;
    return Container(
      width: 104,
      height: 120,
      padding: const EdgeInsets.fromLTRB(9, 10, 9, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: KipuColores.tinta.withValues(alpha: .14),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 54, height: 6, color: color),
          const SizedBox(height: 4),
          Container(width: 36, height: 3.5, color: const Color(0xFFD5D4DE)),
          const SizedBox(height: 8),
          fila(suave, suave),
          for (var i = 0; i < 9; i++)
            fila(
              const Color(0xFFEDEDF2),
              Color.lerp(color, Colors.white, .85)!,
            ),
        ],
      ),
    );
  }
}

/// Miniatura de una hoja de Excel.
class _MiniExcel extends StatelessWidget {
  final Color color;
  const _MiniExcel(this.color);

  @override
  Widget build(BuildContext context) {
    const linea = Color(0xFFDDE7E1);
    return Container(
      width: 150,
      height: 112,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: KipuColores.tinta.withValues(alpha: .14),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          for (var f = 0; f < 9; f++)
            Expanded(
              child: Row(
                children: [
                  for (var c = 0; c < 6; c++)
                    Expanded(
                      flex: c == 0 ? 2 : 1,
                      child: Container(
                        decoration: BoxDecoration(
                          color: f == 0
                              ? color
                              : (c == 0 ? const Color(0xFFF2F7F4) : null),
                          border: const Border(
                            right: BorderSide(color: linea, width: .8),
                            bottom: BorderSide(color: linea, width: .8),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Ventana de descarga: formato con vista previa y periodo. Los periodos sin
/// notas salen deshabilitados. Devuelve (formato, periodos elegidos).
class _PanelDescarga extends StatefulWidget {
  final String subtitulo;
  final List<Periodo> periodos;
  final int periodo;
  final Set<int> conNotas;

  /// Lo que hay en cada periodo.
  final Map<int, HojaRegistro> hojas;
  final bool hoja;
  final Color color;
  const _PanelDescarga({
    required this.subtitulo,
    required this.periodos,
    required this.periodo,
    required this.conNotas,
    required this.hojas,
    required this.hoja,
    required this.color,
  });

  @override
  State<_PanelDescarga> createState() => _PanelDescargaState();
}

class _PanelDescargaState extends State<_PanelDescarga> {
  var _formato = 'pdf';

  /// 0 = todo el año.
  late int _periodo = widget.conNotas.contains(widget.periodo)
      ? widget.periodo
      : (widget.conNotas.isEmpty
            ? widget.periodo
            : (widget.conNotas.toList()..sort()).first);

  bool get _hayNotas => widget.conNotas.isNotEmpty;
  Color get _color => _formato == 'pdf' ? _rojoPdf : _verdeExcel;
  List<int> get _elegidos =>
      _periodo == 0 ? (widget.conNotas.toList()..sort()) : [_periodo];

  /// «7 columnas · 21 estudiantes» de lo que se va a descargar.
  String get _contenido {
    final hojas = [for (final p in _elegidos) ?widget.hojas[p]];
    final columnas = hojas.fold(0, (n, h) => n + h.columnas.length);
    final estudiantes = {
      for (final h in hojas)
        for (final e in h.estudiantes) e.id,
    }.length;
    String cuantos(int n, String uno) => '$n $uno${n == 1 ? '' : 's'}';
    return [
      if (_periodo == 0) cuantos(hojas.length, 'periodo'),
      cuantos(columnas, 'columna'),
      cuantos(estudiantes, 'estudiante'),
    ].join(' · ');
  }

  Widget _tarjeta(String f) {
    final pdf = f == 'pdf';
    final color = pdf ? _rojoPdf : _verdeExcel;
    final activo = _formato == f;
    final chico = widget.hoja;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: activo ? color : _linea, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => setState(() => _formato = f),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: activo
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: .14),
                      spreadRadius: 4,
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: chico ? 120 : 160,
                decoration: BoxDecoration(
                  color: Color.lerp(color, Colors.white, .9),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Transform.scale(
                    scale: chico ? .8 : 1,
                    child: pdf ? _MiniPdf(widget.color) : _MiniExcel(color),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _Formato(pdf ? 'PDF' : 'XLSX', color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pdf ? 'PDF' : 'Excel',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          pdf
                              ? 'Para imprimir, firmar o enviar'
                              : 'Para editar o sacar cálculos',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: KipuColores.gris,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: activo ? color : const Color(0xFFD5D4DE),
                        width: activo ? 7 : 2,
                      ),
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

  Widget _chip(int p, String texto) {
    final habil = p == 0 ? _hayNotas : widget.conNotas.contains(p);
    final activo = habil && _periodo == p;
    final chip = Material(
      color: activo ? widget.color : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: habil ? () => setState(() => _periodo = p) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
          child: Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
              color: activo
                  ? Colors.white
                  : (habil ? KipuColores.tinta : const Color(0xFFB4B2C2)),
            ),
          ),
        ),
      ),
    );
    return Expanded(
      flex: p == 0 ? 3 : (_periodo == p ? 3 : 2),
      child: habil ? chip : Tooltip(message: 'Sin notas todavía', child: chip),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    String corto(int i) {
      final n = w.periodos[i - 1].nombre.split(' ');
      return i == _periodo && n.length > 1
          ? '${n.first} ${n.last.substring(0, min(3, n.last.length))}'
          : n.first;
    }

    final chips = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: KipuColores.fondo,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
      children: [
        for (var i = 1; i <= w.periodos.length; i++) _chip(i, corto(i)),
        _chip(0, 'Todo el año'),
      ],
      ),
    );
    final periodo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Periodo',
          style: TextStyle(
            fontSize: 13,
            color: KipuColores.gris,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        chips,
        Padding(
          padding: const EdgeInsets.only(top: 10, left: 2),
          child: Text(
            _hayNotas
                ? 'Se descarga: $_contenido'
                : 'Todavía no hay notas en ningún periodo.',
            style: TextStyle(
              fontSize: 13,
              color: _hayNotas ? KipuColores.gris : _rojo,
            ),
          ),
        ),
      ],
    );
    final descargar = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: _color,
        padding: const EdgeInsets.symmetric(vertical: 17),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      onPressed: _hayNotas
          ? () => Navigator.pop(context, (_formato, _elegidos))
          : null,
      icon: const KipuIcon(KipuIcono.descargar, size: 20, color: Colors.white),
      label: Text(
        'Descargar ${_formato == 'pdf' ? 'PDF' : 'Excel'}',
        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
      ),
    );

    return Padding(
      padding: w.hoja
          ? const EdgeInsets.fromLTRB(16, 0, 16, 20)
          : const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CabezaHoja(
            icono: KipuIcono.descargar,
            color: ColorAccion.pdf,
            titulo: 'Descargar registro',
            subtitulo: w.subtitulo,
          ),
          const SizedBox(height: 14),
          if (w.hoja) ...[
            _tarjeta('pdf'),
            const SizedBox(height: 10),
            _tarjeta('xlsx'),
          ] else
            Row(
              children: [
                Expanded(child: _tarjeta('pdf')),
                const SizedBox(width: 16),
                Expanded(child: _tarjeta('xlsx')),
              ],
            ),
          const SizedBox(height: 18),
          periodo,
          const SizedBox(height: 20),
          if (w.hoja)
            descargar
          else
            Row(
              children: [
                SizedBox(
                  width: 140,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: KipuColores.fondo,
                      foregroundColor: KipuColores.gris,
                      padding: const EdgeInsets.symmetric(vertical: 17),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Cancelar',
                      style: TextStyle(fontSize: 15.5),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: descargar),
              ],
            ),
        ],
      ),
    );
  }
}

/// Se está preparando la descarga: otro toque no abre dos ventanas.
var _abriendoDescarga = false;

Future<void> _descargarRegistro(
  BuildContext context, {
  required CursoConColegio datos,
  required int periodo,
  required List<Periodo> periodos,
  required List<Estudiante> estudiantes,
  required ColoresRegistro colores,
  required Escala? Function(RegistroColumna) escalaDe,
  required ModeloRegistro modelo,
  required Escala escalaLogro,
}) async {
  if (_abriendoDescarga) return;
  _abriendoDescarga = true;
  final cur = datos.curso;
  final ancho = MediaQuery.sizeOf(context).width >= 700;
  final subtitulo =
      '${cur.nombre} · ${_gradoCorto(cur)} · ${datos.colegio.nombre}';

  final conNotas = <int>{};
  final hojas = <int, HojaRegistro>{};
  final hojasCneb = <int, HojaCneb>{};
  final comps = modelo.lista;
  try {
  final config = await db.verAnioActivo().asyncExpand(db.verConfigAcademica).first;
  final cfgs = await db.verConfigsColumnas().first;
  final instrumentos = await db.verInstrumentosDeColumnas().first;

  // Lo que hay en cada periodo, para saber cuáles se pueden descargar.
  for (var p = 1; p <= periodos.length; p++) {
    final columnas = await db.verColumnas(cur.id, p).first;
    // Asistencia y participación al día antes de descargar.
    await db.actualizarAutomaticas(cursoId: cur.id, periodo: p, config: config);
    final notas = await db.verNotasRegistro(cur.id, p).first;
    final lista = estudiantes.where((e) => estaEnPeriodo(e, p)).toList()
      ..sort((a, b) => claveOrden(a).compareTo(claveOrden(b)));
    hojas[p] = HojaRegistro(
      periodo: periodos[p - 1].nombre,
      estudiantes: lista,
      // Las ocultas no van.
      columnas: [
        for (final c in columnas)
          if (tieneEscala(c.tipo) && !(cfgs[c.id]?.ocultaEnDescarga ?? false))
            c,
      ],
      notas: notas,
    );
    if (!modelo.cneb) continue;
    final evidencias = repartirPorCompetencia(
      comps,
      hojas[p]!.columnas,
      cfgs,
      instrumentos,
    ).evidencias;
    final logros = await db.verLogros(cur.id, p).first;
    hojasCneb[p] = HojaCneb(
      periodo: periodos[p - 1].nombre,
      estudiantes: lista,
      evidencias: evidencias,
      notas: notas,
      logros: logros,
      conclusiones: await db.verConclusiones(cur.id, p).first,
      configs: cfgs,
    );
    if (comps.any((c) => logros[c.id]?.isNotEmpty ?? false)) conNotas.add(p);
    // La vista previa muestra solo las evidencias, en el orden de la descarga.
    hojas[p] = HojaRegistro(
      periodo: periodos[p - 1].nombre,
      estudiantes: lista,
      columnas: [for (final c in comps) ...?evidencias[c.id]],
      notas: notas,
    );
  }
  conNotas.addAll([
    for (final MapEntry(key: p, value: h) in hojas.entries)
      if (h.columnas.any((c) => h.notas[c.id]?.isNotEmpty ?? false)) p,
  ]);
  } finally {
    _abriendoDescarga = false;
  }
  if (!context.mounted) return;

  final panel = _PanelDescarga(
    subtitulo: subtitulo,
    periodos: periodos,
    periodo: periodo,
    conNotas: conNotas,
    hojas: hojas,
    hoja: !ancho,
    color: colores.calculadas,
  );
  final (String, List<int>)? elegido = ancho
      ? await showDialog(
          context: context,
          barrierColor: const Color(0x661F1B2E),
          builder: (_) => Dialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: SingleChildScrollView(child: panel),
            ),
          ),
        )
      : await showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.white,
          showDragHandle: true,
          barrierColor: const Color(0x661F1B2E),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          builder: (ctx) => ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * .9,
            ),
            child: SafeArea(child: SingleChildScrollView(child: panel)),
          ),
        );
  if (elegido == null || !context.mounted) return;
  final (formato, elegidos) = elegido;
  final pdf = formato == 'pdf';
  if (modelo.cneb) {
    // Solo las competencias que se trabajaron en lo que se descarga.
    final trabajadas = {
      for (final p in elegidos)
        for (final x in modelo.visibles(
          p,
          hojasCneb[p]!.evidencias,
          hojasCneb[p]!.logros,
        ))
          x.id,
    };
    final c = ReporteCneb(
      colegio: datos.colegio.nombre,
      curso: cur,
      docente: await db.leerAjuste('nombre') ?? '',
      firma: await db.leerFirmaDocente(),
      oficiales: await db.leerOficiales(datos.colegio.id),
      alcance: elegidos.length > 1
          ? 'Año completo'
          : periodos[elegidos.first - 1].nombre,
      competencias: trabajadas.isEmpty
          ? comps
          : [
              for (final x in comps)
                if (trabajadas.contains(x.id)) x,
            ],
      codigosPropios: codigosCompetencias(modelo.conTransversales(cur.nivel)),
      tonos: _coloresComp(modelo.conTransversales(cur.nivel)),
      escala: escalaLogro,
      escalaDe: escalaDe,
      hojas: [for (final p in elegidos) hojasCneb[p]!],
      pideConclusiones: modelo.conclusiones,
    );
    if (!context.mounted) return;
    await descargarArchivo(
      context,
      nombre: c.archivo,
      tipo: pdf ? TipoArchivo.pdf : TipoArchivo.excel,
      que: 'Registro',
      crear: () async => pdf ? await pdfRegistroCneb(c) : excelRegistroCneb(c),
    );
    return;
  }
  final r = ReporteRegistro(
    colegio: datos.colegio.nombre,
    curso: cur,
    docente: await db.leerAjuste('nombre') ?? '',
    firma: await db.leerFirmaDocente(),
    color: colores.calculadas,
    alcance: elegidos.length > 1
        ? 'Año completo'
        : periodos[elegidos.first - 1].nombre,
    hojas: [for (final p in elegidos) hojas[p]!],
    escalaDe: escalaDe,
  );
  if (!context.mounted) return;
  await descargarArchivo(
    context,
    nombre: r.archivo,
    tipo: pdf ? TipoArchivo.pdf : TipoArchivo.excel,
    que: 'Registro',
    crear: () async => pdf ? await pdfRegistro(r) : excelRegistro(r),
  );
}

typedef _Opcion = (String accion, KipuIcono icono, String texto, Color color);

const _opciones = <_Opcion>[
  ('columna', KipuIcono.columna, 'Nueva columna', ColorAccion.subir),
  ('azar', KipuIcono.dado, 'Alumno al azar', Color(0xFFFF3B7F)),
  ('refuerzo', KipuIcono.diana, 'Plan de refuerzo', Color(0xFFF59E0B)),
  ('estudiante', KipuIcono.secciones, 'Nuevo estudiante', ColorAccion.agregar),
  ('importar', KipuIcono.pegar, 'Importar estudiantes', ColorAccion.copiar),
  ('columnas', KipuIcono.copia, 'Importar columnas', ColorAccion.mover),
  ('avisar', KipuIcono.whatsapp, 'Avisar a las familias', Color(0xFF25A35A)),
  ('equipos', KipuIcono.equipo, 'Equipos', Color(0xFF14AEEF)),
  ('modelo', KipuIcono.rubrica, 'Modelo de registro', Color(0xFF0FA47F)),
  ('colores', KipuIcono.paleta, 'Colores del registro', Color(0xFFC13BD9)),
];

/// Sin estudiantes solo tiene sentido agregarlos.
List<_Opcion> _opcionesDe({required bool sinEstudiantes}) => [
  for (final o in _opciones)
    if (!sinEstudiantes || const {'estudiante', 'importar'}.contains(o.$1)) o,
];

Future<void> _accionRegistro(
  BuildContext context,
  String v, {
  required CursoConColegio datos,
  required int periodo,
  required List<Periodo> periodos,
  required ColoresRegistro colores,
  required List<Estudiante> estudiantes,
  required List<GrupoEquipos> grupos,
  required VoidCallback nuevaColumna,
}) async {
  final id = datos.curso.id;
  switch (v) {
    case 'columna':
      nuevaColumna();
    case 'azar':
      await _alumnoAlAzar(context, estudiantes, colores);
    case 'estudiante':
      await abrirFicha(
        context,
        datos: datos,
        periodo: periodo,
        periodos: periodos,
        color: colores.base,
      );
    case 'importar':
      await importarEstudiantes(
        context,
        id,
        periodo: periodo,
      );
    case 'columnas':
      await _importarColumnas(context, datos, periodo, periodos, colores);
    case 'equipos':
      await _editarEquipos(context, id, estudiantes, grupos, colores);
    case 'modelo':
      await _elegirModelo(context, datos, colores);
    case 'colores':
      await _editarColores(context, id, colores);
  }
}

/// Botón flotante "+" que despliega todas las opciones de abajo hacia arriba.
class _BotonMas extends StatelessWidget {
  final ColoresRegistro colores;
  final bool sinEstudiantes;
  final ValueChanged<String> onAccion;
  const _BotonMas({
    required this.colores,
    required this.sinEstudiantes,
    required this.onAccion,
  });

  Future<void> _abrir(BuildContext context) async {
    final v = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: KipuColores.tinta.withValues(alpha: .35),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, _, _) => SafeArea(
        child: Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // En pantallas bajas las opciones se deslizan.
                Flexible(
                  child: SingleChildScrollView(
                    reverse: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                for (final (accion, icono, texto, color) in _opcionesDe(
                  sinEstudiantes: sinEstudiantes,
                ).reversed)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: accion == 'columna' ? 16 : 10,
                      ),
                      child: Material(
                        color: Colors.white,
                        elevation: 2,
                        shadowColor: KipuColores.tinta.withValues(alpha: .3),
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => Navigator.pop(ctx, accion),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 9, 18, 9),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Cuadrito(icono, color, tam: 32),
                                const SizedBox(width: 12),
                                Text(
                                  texto,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: KipuColores.tinta,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                      ],
                    ),
                  ),
                ),
                FloatingActionButton(
                  heroTag: null,
                  backgroundColor: KipuColores.tinta,
                  shape: const CircleBorder(),
                  onPressed: () => Navigator.pop(ctx),
                  child: const KipuIcon(
                    KipuIcono.cerrar,
                    size: 26,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      transitionBuilder: (_, anim, _, child) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, .06),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
          child: child,
        ),
      ),
    );
    if (v != null) onAccion(v);
  }

  @override
  Widget build(BuildContext context) => FloatingActionButton(
    tooltip: 'Más opciones',
    backgroundColor: colores.calculadas,
    shape: const CircleBorder(),
    onPressed: () => _abrir(context),
    child: const KipuIcon(KipuIcono.agregar, size: 28, color: Colors.white),
  );
}

class _SinEstudiantes extends StatelessWidget {
  final ColoresRegistro colores;
  final String periodo;
  final ValueChanged<String> onAccion;
  const _SinEstudiantes({
    required this.colores,
    required this.periodo,
    required this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    Widget opcion(
      KipuIcono icono,
      String titulo,
      String detalle,
      VoidCallback onTap, {
      bool principal = false,
    }) {
      final texto = principal ? Colors.white : KipuColores.tinta;
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Material(
          color: principal ? colores.calculadas : KipuColores.fondo,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  KipuIcon(
                    icono,
                    size: 28,
                    color: principal ? Colors.white : colores.calculadas,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: texto,
                          ),
                        ),
                        Text(
                          detalle,
                          style: TextStyle(
                            fontSize: 13,
                            color: texto.withValues(alpha: .75),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Center(
      child: SingleChildScrollView(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 440),
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              KipuIcon(
                KipuIcono.secciones,
                size: 54,
                color: colores.calculadas,
              ),
              const SizedBox(height: 14),
              Text(
                'Aún no hay estudiantes en el $periodo',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                'Agrégalos una sola vez: siguen en los bimestres que vienen.',
                textAlign: TextAlign.center,
                style: TextStyle(color: KipuColores.gris),
              ),
              const SizedBox(height: 6),
              opcion(
                KipuIcono.pegar,
                'Importar estudiantes',
                'Pega la lista o sube la plantilla de Excel',
                () => onAccion('importar'),
                principal: true,
              ),
              opcion(
                KipuIcono.secciones,
                'Agregar uno por uno',
                'Nombre, foto, DNI y apoderado',
                () => onAccion('estudiante'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────── Tabla ─────────────────────────────────

class _Tabla extends StatefulWidget {
  final bool ancho;
  /// Los que se ven (filtrados por la búsqueda).
  final List<Estudiante> estudiantes;

  /// Todos los del periodo: para la media y el número de lista.
  final List<Estudiante> todos;
  final VoidCallback onLimpiar;
  final List<RegistroColumna> columnas;
  final Map<int, Map<int, String>> notas;
  final Map<int, (int, int)> conducta;
  final ColoresRegistro colores;
  final Escala? Function(RegistroColumna) escalaDe;
  final Map<int, Instrumento> instrumentos;
  final Map<int, ConfigColumna> configs;
  final Escala? letras;
  final Map<int, Map<int, String>> comentarios;
  final VoidCallback onNueva;
  final ValueChanged<Estudiante> onEstudiante;
  final ValueChanged<Estudiante> onConducta;
  final ValueChanged<RegistroColumna> onColumna;
  final void Function(Estudiante, RegistroColumna) onCelda;

  const _Tabla({
    super.key,
    required this.ancho,
    required this.estudiantes,
    required this.todos,
    required this.onLimpiar,
    required this.columnas,
    required this.notas,
    required this.conducta,
    required this.colores,
    required this.escalaDe,
    this.instrumentos = const {},
    this.configs = const {},
    this.letras,
    this.comentarios = const {},
    required this.onNueva,
    required this.onEstudiante,
    required this.onConducta,
    required this.onColumna,
    required this.onCelda,
  });

  @override
  State<_Tabla> createState() => _TablaState();
}

class _TablaState extends State<_Tabla> {
  final _h = ScrollController();
  // Tres listas verticales (nombres, notas y columna fija) que se mueven juntas.
  final _v = [ScrollController(), ScrollController(), ScrollController()];
  bool _moviendo = false;

  @override
  void initState() {
    super.initState();
    for (final c in _v) {
      c.addListener(() => _unir(c));
    }
  }

  void _unir(ScrollController desde) {
    if (_moviendo) return;
    _moviendo = true;
    for (final c in _v) {
      if (c != desde && c.hasClients && c.offset != desde.offset) {
        c.jumpTo(desde.offset);
      }
    }
    _moviendo = false;
  }

  @override
  void dispose() {
    _h.dispose();
    for (final c in _v) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final ancho = w.ancho;
    final nombreW = ancho ? 330.0 : 176.0;
    final celdaW = ancho ? 120.0 : 64.0;
    final cabH = ancho ? 96.0 : 52.0;
    final filaH = ancho ? 58.0 : 54.0;
    final agregarW = ancho ? 84.0 : 60.0;
    final fijaW = ancho ? 132.0 : 72.0;
    final fija = w.columnas.where((c) => c.fijada).firstOrNull;
    final libres = w.columnas.where((c) => !c.fijada).toList();
    final c = w.colores;
    final numeroDe = {
      for (final (i, e) in w.todos.indexed) e.id: i + 1,
    };

    String? codigoDe(int? id) => id == null
        ? null
        : w.columnas.where((x) => x.id == id).firstOrNull?.codigo;

    // Columna que recupera a cada columna: {original: recuperación}.
    final recuperadaPor = <int, RegistroColumna>{};
    for (final x in w.columnas) {
      final r = w.configs[x.id]?.recupera;
      if (r != null) recuperadaPor[r] = x;
    }

    /// Nota que se ve: con recuperación, la que cuenta según el docente.
    (String?, bool) notaDe(RegistroColumna col, Estudiante e) {
      final v = w.notas[col.id]?[e.id];
      final rec = recuperadaPor[col.id];
      final esc = w.escalaDe(col);
      if (rec == null || esc == null) return (v, false);
      final r = w.notas[rec.id]?[e.id];
      final ef = notaConRecuperacion(
        v,
        r,
        esc,
        masAlta: w.configs[rec.id]?.recuperaMasAlta ?? true,
      );
      return (ef, ef != v);
    }

    String? letraDe(RegistroColumna col, String? v) {
      final esc = w.escalaDe(col);
      final l = w.letras;
      if (v == null || esc == null || l == null || !esc.numerica) return null;
      if (!(w.configs[col.id]?.mostrarLetra ?? false)) return null;
      return letraDeNumero(v, esc, l);
    }

    Widget pie(RegistroColumna col, double ancho, {bool fijada = false}) =>
        _CeldaMedia(
          texto: tieneEscala(col.tipo)
              ? mediaColumna([
                  for (final e in w.todos) ?notaDe(col, e).$1,
                ], w.escalaDe(col))
              : null,
          escala: w.escalaDe(col),
          ancho: ancho,
          alto: filaH,
          fijada: fijada,
        );

    // La última fila de cada lista es la media, pegada al último estudiante.
    Widget lista(
      int i,
      Widget Function(Estudiante e, int i) fila,
      Widget media,
    ) => ListView.builder(
      controller: _v[i],
      padding: const EdgeInsets.only(bottom: 90),
      itemExtent: filaH,
      itemCount: w.estudiantes.length + 1,
      itemBuilder: (_, k) =>
          k < w.estudiantes.length ? fila(w.estudiantes[k], k) : media,
    );

    final nombres = AnimatedBuilder(
      animation: _h,
      builder: (_, child) => Container(
        width: nombreW,
        decoration: BoxDecoration(
          color: c.nombres,
          boxShadow: _h.hasClients && _h.offset > 2
              ? [
                  BoxShadow(
                    color: KipuColores.tinta.withValues(alpha: .12),
                    blurRadius: 14,
                    offset: const Offset(4, 0),
                  ),
                ]
              : null,
        ),
        child: child,
      ),
      child: Column(
        children: [
          Container(
            height: cabH,
            color: c.cabecera,
            alignment: Alignment.bottomLeft,
            padding: EdgeInsets.fromLTRB(ancho ? 18 : 12, 0, 0, 12),
            child: Text(
              'Estudiante',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: c.tintaCabecera,
              ),
            ),
          ),
          Expanded(
            child: lista(
              0,
              (e, i) => _CeldaNombre(
                estudiante: e,
                numero: numeroDe[e.id] ?? i + 1,
                ancho: ancho,
                conducta: w.conducta[e.id] ?? (0, 0),
                onTap: () => w.onEstudiante(e),
                onConducta: () => w.onConducta(e),
              ),
              Container(
                alignment: Alignment.centerLeft,
                padding: EdgeInsets.only(left: ancho ? 18 : 12),
                color: c.cabecera,
                child: Text(
                  ancho ? 'Media de la columna' : 'Media',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.tintaCabecera,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    // La nota se calcula una sola vez por celda.
    Widget celda(
      RegistroColumna col,
      Estudiante e,
      double ancho, {
      bool fijada = false,
    }) {
      final (valor, recuperada) = notaDe(col, e);
      return _Celda(
        valor: valor,
        recuperada: recuperada,
        comentario: w.comentarios[col.id]?[e.id],
        letra: letraDe(col, valor),
        escala: w.escalaDe(col),
        calculada: col.tipo == 'calculada',
        automatica: esAutomatica(col.tipo),
        fijada: fijada,
        colores: c,
        ancho: ancho,
        onTap: () => w.onCelda(e, col),
      );
    }

    final anchoNotas = libres.length * celdaW + agregarW;
    final notas = Scrollbar(
      controller: _h,
      thumbVisibility: ancho,
      child: SingleChildScrollView(
        controller: _h,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: anchoNotas,
          child: Column(
            children: [
              SizedBox(
                height: cabH,
                child: Row(
                  children: [
                    for (final col in libres)
                      _CabeceraColumna(
                        columna: col,
                        escala: w.escalaDe(col),
                        instrumento: w.instrumentos[col.id],
                        config: w.configs[col.id],
                        recupera: codigoDe(w.configs[col.id]?.recupera),
                        colores: c,
                        ancho: celdaW,
                        compacta: !ancho,
                        onTap: () => w.onColumna(col),
                      ),
                    Container(
                      width: agregarW,
                      color: c.cabecera,
                      alignment: Alignment.center,
                      child: _BotonAgregarColumna(
                        color: c.calculadas,
                        onTap: w.onNueva,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: lista(
                  1,
                  (e, _) => Row(
                    children: [
                      for (final col in libres)
                        celda(col, e, celdaW),
                      Container(
                        width: agregarW,
                        decoration: const BoxDecoration(
                          border: Border(bottom: BorderSide(color: _linea)),
                        ),
                      ),
                    ],
                  ),
                  ColoredBox(
                    color: c.cabecera,
                    child: Row(
                      children: [
                        for (final col in libres) pie(col, celdaW),
                        SizedBox(width: agregarW),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    Widget? derecha;
    if (fija != null) {
      derecha = Container(
        width: fijaW,
        decoration: BoxDecoration(
          color: c.fijada,
          boxShadow: [
            BoxShadow(
              color: KipuColores.tinta.withValues(alpha: .16),
              blurRadius: 14,
              offset: const Offset(-4, 0),
            ),
          ],
        ),
        child: Column(
          children: [
            SizedBox(
              height: cabH,
              child: _CabeceraColumna(
                columna: fija,
                escala: w.escalaDe(fija),
                instrumento: w.instrumentos[fija.id],
                config: w.configs[fija.id],
                recupera: codigoDe(w.configs[fija.id]?.recupera),
                colores: c,
                ancho: fijaW,
                compacta: !ancho,
                onTap: () => w.onColumna(fija),
              ),
            ),
            Expanded(
              child: lista(
                2,
                (e, _) => celda(fija, e, fijaW, fijada: true),
                pie(fija, fijaW, fijada: true),
              ),
            ),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(ancho ? 22 : 18),
      child: ColoredBox(
        color: Colors.white,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: PointerDeviceKind.values.toSet(),
            scrollbars: false,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              nombres,
              Expanded(
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: cabH,
                      child: ColoredBox(color: c.cabecera),
                    ),
                    Positioned.fill(child: notas),
                    if (w.estudiantes.isEmpty)
                      Positioned.fill(
                        top: cabH + filaH,
                        child: _AvisoTabla(
                          icono: KipuIcono.buscar,
                          texto: 'Ningún estudiante con ese nombre',
                          accion: 'Limpiar búsqueda',
                          color: c.calculadas,
                          onTap: w.onLimpiar,
                        ),
                      )
                    else if (w.columnas.isEmpty)
                      Positioned.fill(
                        top: cabH,
                        child: _AvisoTabla(
                          icono: KipuIcono.columna,
                          texto: 'Crea tu primera columna para poner notas',
                          accion: 'Nueva columna',
                          color: c.calculadas,
                          onTap: w.onNueva,
                        ),
                      ),
                  ],
                ),
              ),
              ?derecha,
            ],
          ),
        ),
      ),
    );
  }
}

/// Aviso con un botón, sobre la zona de notas vacía.
class _AvisoTabla extends StatelessWidget {
  final KipuIcono icono;
  final String texto;
  final String accion;
  final Color color;
  final VoidCallback onTap;
  const _AvisoTabla({
    required this.icono,
    required this.texto,
    required this.accion,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Cuadrito(icono, color, tam: 48),
          const SizedBox(height: 12),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Material(
            color: Color.lerp(color, Colors.white, .88),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Text(
                  accion,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color.lerp(color, Colors.black, .3),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _BotonAgregarColumna extends StatelessWidget {
  final Color color;
  final VoidCallback onTap;
  const _BotonAgregarColumna({required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Nueva columna',
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Center(child: KipuIcon(KipuIcono.agregar, color: color)),
        ),
      ),
    ),
  );
}

class _CeldaNombre extends StatelessWidget {
  final Estudiante estudiante;
  final int numero;
  final bool ancho;
  final (int, int) conducta;
  final VoidCallback onTap;
  final VoidCallback onConducta;

  const _CeldaNombre({
    required this.estudiante,
    required this.numero,
    required this.ancho,
    required this.conducta,
    required this.onTap,
    required this.onConducta,
  });

  @override
  Widget build(BuildContext context) {
    final e = estudiante;
    final apellidos = ancho
        ? tituloNombre(e.apellidos)
        : apellidoCorto(e.apellidos);
    final nombres = ancho
        ? tituloNombre(e.nombres)
        : tituloNombre(e.nombres).split(' ').first;
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: _linea)),
        ),
        padding: EdgeInsets.only(left: ancho ? 12 : 8, right: ancho ? 12 : 6),
        child: Row(
          children: [
            if (ancho)
              SizedBox(
                width: 24,
                child: Text(
                  '$numero',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFFA3A1B3),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            AvatarEstudiante(e, tam: ancho ? 36 : 30),
            SizedBox(width: ancho ? 12 : 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    apellidos,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ancho ? 15 : 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  Text(
                    nombres,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ancho ? 12.5 : 11.5,
                      color: KipuColores.gris,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            _ChipConducta(conducta: conducta, onTap: onConducta),
          ],
        ),
      ),
    );
  }
}

class _ChipConducta extends StatelessWidget {
  final (int, int) conducta;
  final VoidCallback onTap;
  final String ayuda;
  const _ChipConducta({
    required this.conducta,
    required this.onTap,
    this.ayuda = 'Conducta de hoy',
  });

  @override
  Widget build(BuildContext context) {
    final (p, n) = conducta;
    final vacio = p == 0 && n == 0;
    final bien = p >= n;
    final color = vacio ? const Color(0xFFB5B3C4) : (bien ? _verde : _rojo);
    final fondo = vacio
        ? const Color(0xFFF0F1F6)
        : (bien ? const Color(0xFFDDF4EA) : const Color(0xFFFCE8EB));
    final texto = [if (p > 0) '+$p', if (n > 0) '−$n'].join(' ');
    return Tooltip(
      message: ayuda,
      child: Material(
        color: fondo,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: vacio ? 5 : 6,
              vertical: 5,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                KipuIcon(KipuIcono.sonrisa, size: 17, color: color),
                if (!vacio) ...[
                  const SizedBox(width: 3),
                  Text(
                    texto,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CabeceraColumna extends StatelessWidget {
  final RegistroColumna columna;
  final Escala? escala;
  final Instrumento? instrumento;
  final ConfigColumna? config;

  /// Código de la columna que esta recupera.
  final String? recupera;
  final ColoresRegistro colores;
  final double ancho;
  final bool compacta;
  final VoidCallback onTap;

  const _CabeceraColumna({
    required this.columna,
    required this.escala,
    this.instrumento,
    this.config,
    this.recupera,
    required this.colores,
    required this.ancho,
    required this.compacta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final col = columna;
    final calculada = col.tipo == 'calculada';
    final fondo = col.fijada
        ? colores.fijada
        : (calculada ? colores.calculadas : colores.cabecera);
    final oscuro = col.fijada || calculada;
    final tinta = oscuro ? Colors.white : colores.tintaCabecera;
    final suave = oscuro
        ? Colors.white.withValues(alpha: .75)
        : KipuColores.gris;
    final fecha = col.fecha == null
        ? null
        : DateFormat('d MMM', 'es_PE').format(DateTime.parse(col.fecha!));
    final auto = esAutomatica(col.tipo);
    final detalle = auto
        ? [
            col.tipo == 'asistencia' ? 'Asistencia' : 'Participación',
            escalaCorta(escala),
          ].join(' · ')
        : calculada
        ? (col.fijada ? 'Fija · calculada' : 'Calculada')
        : [
            if (recupera != null) 'Recupera $recupera' else ?fecha,
            escalaCorta(escala),
          ].join(' · ');

    return Material(
      color: fondo,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: ancho,
          child: Padding(
            padding: EdgeInsets.fromLTRB(6, 6, 6, compacta ? 8 : 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!compacta && (calculada || col.fijada))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: KipuIcon(
                      col.fijada
                          ? KipuIcono.chincheta
                          : (col.tipo == 'asistencia'
                                ? KipuIcono.asistencia
                                : (col.tipo == 'participacion'
                                      ? KipuIcono.participa
                                      : KipuIcono.calculadora)),
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        col.codigo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compacta ? 14 : 16,
                          fontWeight: FontWeight.w600,
                          color: tinta,
                        ),
                      ),
                    ),
                    if (esAutomatica(col.tipo)) ...[
                      const SizedBox(width: 3),
                      Tooltip(
                        message: col.tipo == 'asistencia'
                            ? 'Se llena sola con la asistencia'
                            : 'Se llena sola con los + y −',
                        child: KipuIcon(
                          col.tipo == 'asistencia'
                              ? KipuIcono.asistencia
                              : KipuIcono.participa,
                          size: compacta ? 13 : 15,
                          color: tinta,
                        ),
                      ),
                    ],
                    // Las calculadas no se escriben: el candado sobra.
                    if (!calculada && (config?.bloqueada ?? false)) ...[
                      const SizedBox(width: 3),
                      Tooltip(
                        message: 'Columna bloqueada',
                        child: KipuIcon(
                          KipuIcono.candado,
                          size: compacta ? 12 : 14,
                          color: tinta,
                        ),
                      ),
                    ],
                    // En el celular no caben el candado y el instrumento a
                    // la vez: se ve el candado.
                    if (instrumento != null &&
                        !calculada &&
                        !(compacta && (config?.bloqueada ?? false))) ...[
                      const SizedBox(width: 3),
                      Tooltip(
                        message: '${instrumento!.tipo.nombre}: ${instrumento!.nombre}',
                        child: KipuIcon(
                          iconoDe(instrumento!.tipo),
                          size: compacta ? 13 : 15,
                          color: tinta,
                        ),
                      ),
                    ],
                    if (col.enEquipo) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFCE3EE),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Text(
                          'Eq.',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFB8336C),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (!compacta) ...[
                  if ((col.tema ?? '').isNotEmpty)
                    Text(
                      col.tema!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: suave),
                    ),
                  Text(
                    detalle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: oscuro ? suave : const Color(0xFFA3A1B3),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Celda extends StatelessWidget {
  final String? valor;

  /// La nota que se ve viene de la columna de recuperación.
  final bool recuperada;

  /// Letra que acompaña a la nota numérica («16 · A»).
  final String? letra;

  /// Comentario de la nota: se marca con un punto en la esquina.
  final String? comentario;
  final Escala? escala;
  final bool calculada;

  /// Asistencia o participación: se llena sola; sin datos muestra «—».
  final bool automatica;
  final bool fijada;
  final ColoresRegistro colores;
  final double ancho;
  final VoidCallback onTap;

  const _Celda({
    required this.valor,
    this.recuperada = false,
    this.letra,
    this.comentario,
    required this.escala,
    required this.calculada,
    this.automatica = false,
    this.fijada = false,
    required this.colores,
    required this.ancho,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color? fondo = fijada
        ? null
        : (calculada ? colores.celdaCalculada : null);
    return Material(
      color: fondo ?? Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: ancho,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: fijada ? Colors.white.withValues(alpha: .08) : _linea,
              ),
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              (calculada || automatica) && valor == null
                  ? Text(
                      '—',
                      style: TextStyle(
                        color: fijada
                            ? Colors.white.withValues(alpha: .45)
                            : const Color(0xFFB0B4D0),
                      ),
                    )
                  : _conExtras(VistaNota(valor, escala, sobreOscuro: fijada)),
              if ((comentario ?? '').isNotEmpty)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Tooltip(
                    message: comentario!,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE9A23B),
                        shape: BoxShape.circle,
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

  Widget _conExtras(Widget nota) {
    if (letra == null && !recuperada) return nota;
    final suave = fijada
        ? Colors.white.withValues(alpha: .75)
        : KipuColores.gris;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(child: nota),
        if (letra != null) ...[
          const SizedBox(width: 3),
          Text(
            letra!,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: suave,
            ),
          ),
        ],
        if (recuperada)
          Tooltip(
            message: 'Nota de la recuperación',
            child: Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 10),
              child: Text(
                'R',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: fijada ? Colors.white : const Color(0xFF0E7A5F),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Una nota tal como se ve en el registro, según su escala.
class VistaNota extends StatelessWidget {
  final String? valor;
  final Escala? escala;
  final bool sobreOscuro;
  const VistaNota(
    this.valor,
    this.escala, {
    super.key,
    this.sobreOscuro = false,
  });

  @override
  Widget build(BuildContext context) {
    final v = valor;
    final e = escala;
    if (v == null) {
      return Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: sobreOscuro
                ? Colors.white.withValues(alpha: .25)
                : const Color(0xFFDCDDE8),
            width: 1.4,
          ),
        ),
      );
    }
    if (e == null || e.numerica) {
      final n = double.tryParse(v.replaceAll(',', '.'));
      final texto = mostrarNumero(v);
      return ValueListenableBuilder<ColoresNotas>(
        valueListenable: coloresNotas,
        builder: (context, cn, _) {
          final tramo = n == null ? null : cn.tramoDe(n, e);
          // Sin colores: solo se marca en rojo la desaprobada.
          if (tramo == null) {
            final bajo = n != null && e?.aprueba != null && n < e!.aprueba!;
            if (bajo && !sobreOscuro) {
              return _Pastilla(texto, const Color(0xFFFCE8EB), _rojo);
            }
          }
          final color = tramo == null ? null : Color(cn.tramos[tramo].color);
          // El tramo más bajo va resaltado con fondo, como hasta ahora.
          if (tramo == 0 && !sobreOscuro) {
            return _Pastilla(
              texto,
              Color.lerp(color, Colors.white, .88)!,
              color!,
            );
          }
          return Text(
            texto,
            style: TextStyle(
              fontSize: 16,
              fontWeight: color == null ? FontWeight.w500 : FontWeight.w600,
              color: sobreOscuro
                  ? (color == null
                        ? Colors.white
                        : Color.lerp(color, Colors.white, .55))
                  : (color ?? KipuColores.tinta),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );
        },
      );
    }
    final i = e.valores.indexWhere((x) => x.codigo == v);
    if (i < 0) return Text(v);
    final color = Color(e.valores[i].color);
    if (esSiNo(e)) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: Color.lerp(color, Colors.white, .85),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: KipuIcon(
            i == 0 ? KipuIcono.check : KipuIcono.cerrar,
            size: 16,
            color: color,
          ),
        ),
      );
    }
    return i == 0
        ? _Pastilla(v, color, Colors.white)
        : _Pastilla(v, Color.lerp(color, Colors.white, .86)!, color);
  }
}

/// Media de una columna: promedio con un decimal si es numérica, la letra
/// más repetida si es por letras y "9 de 11" si es Logrado / No logrado.
String? mediaColumna(List<String> valores, Escala? e) {
  if (valores.isEmpty) return null;
  if (e == null || e.numerica) {
    final n = [
      for (final v in valores) ?double.tryParse(v.replaceAll(',', '.')),
    ];
    if (n.isEmpty) return null;
    final m = n.reduce((a, b) => a + b) / n.length;
    return m.toStringAsFixed(1).replaceAll('.', ',');
  }
  if (esSiNo(e)) {
    final si = valores.where((v) => v == e.valores.first.codigo).length;
    return '$si de ${valores.length}';
  }
  final cuenta = <String, int>{};
  for (final v in valores) {
    cuenta[v] = (cuenta[v] ?? 0) + 1;
  }
  // Ante empate gana la letra más alta de la escala.
  final orden = [for (final x in e.valores) x.codigo];
  return (cuenta.keys.toList()..sort((a, b) {
        final d = cuenta[b]!.compareTo(cuenta[a]!);
        return d != 0 ? d : orden.indexOf(a).compareTo(orden.indexOf(b));
      }))
      .first;
}

class _CeldaMedia extends StatelessWidget {
  final String? texto;
  final Escala? escala;
  final double ancho;
  final double alto;
  final bool fijada;
  const _CeldaMedia({
    required this.texto,
    required this.escala,
    required this.ancho,
    required this.alto,
    required this.fijada,
  });

  @override
  Widget build(BuildContext context) {
    final t = texto;
    final e = escala;
    var color = fijada ? Colors.white : KipuColores.tinta;
    if (t != null && !fijada && (e == null || e.numerica)) {
      final n = double.tryParse(t.replaceAll(',', '.'));
      if (n != null && e?.aprueba != null && n < e!.aprueba!) color = _rojo;
    }
    return SizedBox(
      width: ancho,
      height: alto,
      child: Center(
        child: Text(
          t ?? '—',
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: t == null
                ? (fijada
                      ? Colors.white.withValues(alpha: .45)
                      : const Color(0xFFB0B4D0))
                : color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// "15.5" → "15,5"; "17.0" → "17".
String mostrarNumero(String v) {
  final n = double.tryParse(v.replaceAll(',', '.'));
  if (n == null) return v;
  return n == n.roundToDouble()
      ? n.toStringAsFixed(0)
      : n.toString().replaceAll('.', ',');
}

class _Pastilla extends StatelessWidget {
  final String texto;
  final Color fondo;
  final Color color;
  const _Pastilla(this.texto, this.fondo, this.color);

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 34),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: fondo,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      texto,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    ),
  );
}

// ─────────────────────────────── Ventanas ───────────────────────────────

// Alumno al azar

Future<void> _alumnoAlAzar(
  BuildContext context,
  List<Estudiante> estudiantes,
  ColoresRegistro colores,
) async {
  if (estudiantes.isEmpty) return;
  await _hoja(context, _AlAzar(estudiantes: estudiantes, colores: colores));
}

/// Ya llamados en esta sesión, por curso: no se repite hasta que salgan todos.
final _llamados = <int, Set<int>>{};

class _AlAzar extends StatefulWidget {
  final List<Estudiante> estudiantes;
  final ColoresRegistro colores;
  const _AlAzar({required this.estudiantes, required this.colores});

  @override
  State<_AlAzar> createState() => _AlAzarState();
}

class _AlAzarState extends State<_AlAzar> {
  final _voz = FlutterTts();
  final _azar = Random();
  late Estudiante _e;
  bool _anotado = false;

  Set<int> get _ya => _llamados[widget.estudiantes.first.cursoId] ??= {};

  @override
  void initState() {
    super.initState();
    _voz.setLanguage('es-ES');
    _voz.setSpeechRate(.45);
    _siguiente();
  }

  @override
  void dispose() {
    _voz.stop();
    super.dispose();
  }

  void _siguiente() {
    var quedan = widget.estudiantes.where((e) => !_ya.contains(e.id)).toList();
    if (quedan.isEmpty) {
      _ya.clear();
      quedan = widget.estudiantes;
    }
    _e = quedan[_azar.nextInt(quedan.length)];
    _ya.add(_e.id);
    _anotado = false;
    _hablar();
  }

  void _hablar() => _voz.speak(
    '${tituloNombre(_e.nombres).split(' ').first} '
    '${tituloNombre(_e.apellidos).split(' ').first}',
  );

  @override
  Widget build(BuildContext context) {
    final base = widget.colores.calculadas;
    final faltan = widget.estudiantes.length - _ya.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Alumno al azar',
          style: TextStyle(
            fontSize: 14,
            color: base,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 18),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: Column(
            key: ValueKey(_e.id),
            children: [
              AvatarEstudiante(_e, tam: 104),
              const SizedBox(height: 14),
              Text(
                tituloNombre(_e.nombres),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                tituloNombre(_e.apellidos),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, color: KipuColores.gris),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        TextButton.icon(
          onPressed: _hablar,
          icon: KipuIcon(KipuIcono.charla, size: 18, color: base),
          label: Text('Repetir nombre', style: TextStyle(color: base)),
        ),
        Text(
          faltan == 0
              ? 'Ya salieron todos; la próxima ronda empieza de nuevo'
              : 'Faltan $faltan por salir',
          style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  foregroundColor: _verde,
                  side: BorderSide(
                    color: _anotado ? _verde : const Color(0xFFCFE9DD),
                  ),
                ),
                onPressed: _anotado
                    ? null
                    : () async {
                        await db.anotarConducta(
                          _e.id,
                          claveFecha(DateTime.now()),
                          true,
                          'Participa',
                        );
                        setState(() => _anotado = true);
                      },
                icon: KipuIcon(
                  _anotado ? KipuIcono.check : KipuIcono.participa,
                  size: 20,
                  color: _verde,
                ),
                label: Text(_anotado ? 'Anotado' : '+1 Participa'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: base,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () => setState(_siguiente),
                icon: const KipuIcon(
                  KipuIcono.dado,
                  size: 20,
                  color: Colors.white,
                ),
                label: const Text('Otro alumno'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// Importar columnas

Future<void> _importarColumnas(
  BuildContext context,
  CursoConColegio destino,
  int periodo,
  List<Periodo> periodos,
  ColoresRegistro colores,
) async {
  final todas = await db.todasLasColumnas();
  final cursos = await db.verCursos().first;
  if (!context.mounted) return;
  // Agrupadas por registro de origen: (curso, periodo).
  final grupos = <(int, int), List<RegistroColumna>>{};
  for (final c in todas) {
    if (c.cursoId == destino.curso.id && c.periodo == periodo) continue;
    (grupos[(c.cursoId, c.periodo)] ??= []).add(c);
  }
  CursoConColegio? curso(int id) =>
      cursos.where((c) => c.curso.id == id).firstOrNull;
  String nombre(int p) =>
      p >= 1 && p <= periodos.length ? periodos[p - 1].nombre : '$p.° periodo';
  final orden = grupos.keys.toList()
    ..sort((a, b) {
      // Primero este mismo curso, luego el mismo periodo en otras secciones.
      int peso((int, int) k) =>
          k.$1 == destino.curso.id ? 0 : (k.$2 == periodo ? 1 : 2);
      return peso(a).compareTo(peso(b));
    });
  final base = colores.calculadas;
  final elegido = await _hoja<(int, int)>(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabezaHoja(
          icono: KipuIcono.copia,
          color: base,
          titulo: 'Importar columnas',
          subtitulo:
              'Se copian los códigos, temas y escalas, sin notas, al ${nombre(periodo)}',
        ),
        const SizedBox(height: 10),
        if (orden.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Todavía no hay otros registros con columnas.',
              textAlign: TextAlign.center,
              style: TextStyle(color: KipuColores.gris),
            ),
          ),
        for (final k in orden)
          if (curso(k.$1) case final c?)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: k.$1 == destino.curso.id
                  ? const Cuadrito(KipuIcono.calendario, ColorAccion.mover)
                  : const Cuadrito(KipuIcono.cursos, ColorAccion.copiar),
              title: Text(
                k.$1 == destino.curso.id
                    ? nombre(k.$2)
                    : '${c.curso.nombre} · ${_gradoCorto(c.curso)} · ${nombre(k.$2)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                grupos[k]!.map((x) => x.codigo).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => Navigator.pop(context, k),
            ),
      ],
    ),
  );
  if (elegido == null) return;
  final copiadas = grupos[elegido]!;
  await db.copiarColumnas(copiadas, destino.curso.id, periodo);
  if (!context.mounted) return;
  final n = copiadas.length;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        n == 1 ? 'Se copió 1 columna, sin notas.' : 'Se copiaron $n columnas, sin notas.',
      ),
    ),
  );
}

/// Ventana centrada del registro (nota, conducta, equipos, colores...).
Future<T?> _hoja<T>(
  BuildContext context,
  Widget contenido, {
  double ancho = 480,
}) => showDialog<T>(
  context: context,
  barrierColor: const Color(0x661F1B2E),
  builder: (ctx) => Dialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    clipBehavior: Clip.antiAlias,
    insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: ancho),
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(ctx).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
          child: contenido,
        ),
      ),
    ),
  ),
);

/// Avisa antes de cerrar una ventana que tiene cambios sin guardar.
class _AvisaSiSale extends StatelessWidget {
  final bool cambios;
  final Widget child;
  const _AvisaSiSale({required this.cambios, required this.child});

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !cambios,
    onPopInvokedWithResult: (salio, _) async {
      if (salio) return;
      if (await _salirSinGuardar(context) && context.mounted) {
        Navigator.pop(context);
      }
    },
    child: child,
  );
}

Future<bool> _salirSinGuardar(BuildContext context) => confirmar(
  context,
  '¿Salir sin guardar?',
  'Se perderán los cambios que hiciste.',
  accion: 'Salir',
);

/// Botón de fondo suave para las acciones de las ventanas.
class _BotonSuave extends StatelessWidget {
  final KipuIcono icono;
  final String texto;
  final Color color;
  final VoidCallback onTap;
  const _BotonSuave(this.icono, this.texto, this.color, this.onTap);

  @override
  Widget build(BuildContext context) => Material(
    color: Color.lerp(color, Colors.white, .88),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            KipuIcon(icono, size: 17, color: color),
            const SizedBox(width: 7),
            Text(
              texto,
              style: TextStyle(
                fontSize: 13.5,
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

/// Un número con − y + a los lados.
class _Contador extends StatelessWidget {
  final int valor;
  final Color color;
  final VoidCallback? onMenos;
  final VoidCallback? onMas;
  const _Contador({
    required this.valor,
    required this.color,
    required this.onMenos,
    required this.onMas,
  });

  @override
  Widget build(BuildContext context) {
    Widget paso(String signo, String ayuda, VoidCallback? f) => Tooltip(
      message: ayuda,
      child: Material(
        color: f == null
            ? KipuColores.fondo
            : Color.lerp(color, Colors.white, .88),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: f,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: Text(
                signo,
                style: TextStyle(
                  fontSize: 19,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  color: f == null ? const Color(0xFFB4B2C2) : color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        paso('−', 'Menos', onMenos),
        SizedBox(
          width: 34,
          child: Text(
            '$valor',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
        paso('+', 'Más', onMas),
      ],
    );
  }
}

class _CabezaHoja extends StatelessWidget {
  final Widget? avatar;
  final KipuIcono? icono;
  final Color color;
  final String titulo;
  final String subtitulo;
  final Widget? cola;
  const _CabezaHoja({
    this.avatar,
    this.icono,
    required this.color,
    required this.titulo,
    required this.subtitulo,
    this.cola,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ?avatar,
      if (icono != null) Cuadrito(icono!, color, tam: 44),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 19.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              subtitulo,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: KipuColores.gris),
            ),
          ],
        ),
      ),
      ?cola,
      const SizedBox(width: 6),
      Material(
        color: KipuColores.fondo,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          // maybePop: la ventana puede avisar si hay algo sin guardar.
          onTap: () => Navigator.maybePop(context),
          child: const Tooltip(
            message: 'Cerrar',
            child: SizedBox(
              width: 36,
              height: 36,
              child: Center(
                child: KipuIcon(
                  KipuIcono.cerrar,
                  size: 18,
                  color: KipuColores.gris,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _Tecla extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final Color? fondo;
  final double alto;
  const _Tecla({
    required this.child,
    required this.onTap,
    this.fondo,
    this.alto = 54,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: fondo ?? KipuColores.fondo,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SizedBox(
        height: alto,
        child: Center(child: child),
      ),
    ),
  );
}

// Poner nota

/// Una columna en la que se puede poner nota desde la hoja.
class _ColNota {
  final RegistroColumna columna;
  final Escala escala;
  final ConfigColumna config;
  final Map<int, int> equipos;
  final Map<int, String> notas;

  const _ColNota({
    required this.columna,
    required this.escala,
    required this.config,
    required this.equipos,
    required this.notas,
  });
}

Future<void> _ponerNota(
  BuildContext context, {
  required List<_ColNota> columnas,
  required int columna,
  required List<Estudiante> estudiantes,
  required int inicio,
  required ColoresRegistro colores,
}) => _hoja(
  context,
  _PonerNota(
    columnas: columnas,
    columna: columna < 0 ? 0 : columna,
    estudiantes: estudiantes,
    inicio: inicio,
    colores: colores,
  ),
);

class _PonerNota extends StatefulWidget {
  final List<_ColNota> columnas;
  final int columna;
  final List<Estudiante> estudiantes;
  final int inicio;
  final ColoresRegistro colores;

  const _PonerNota({
    required this.columnas,
    required this.columna,
    required this.estudiantes,
    required this.inicio,
    required this.colores,
  });

  @override
  State<_PonerNota> createState() => _PonerNotaState();
}

class _PonerNotaState extends State<_PonerNota> {
  late int _i = widget.inicio;
  late int _c = widget.columna;

  /// Notas de cada columna, se van actualizando al guardar.
  late final List<Map<int, String>> _todas = [
    for (final x in widget.columnas) {...x.notas},
  ];
  late String _texto = _inicial();
  String? _error;

  /// Ya se empezó a escribir en esta celda: antes de eso, la primera tecla
  /// reemplaza la nota que había en vez de pegarse a ella.
  bool _escribiendo = false;

  /// Guardando: un doble toque no salta a un estudiante.
  bool _ocupado = false;
  final _foco = FocusNode();

  /// Comentarios por columna: {columna: {estudiante: texto}}.
  final Map<int, Map<int, String>> _coments = {};
  final _coment = TextEditingController();
  final _focoComent = FocusNode();
  bool _verComentario = false;

  static const _frases = [
    'Entregó tarde',
    'No entregó',
    'No asistió',
    'Justificado',
    'Recuperación pendiente',
    'Copió',
  ];

  _ColNota get _cn => widget.columnas[_c];
  RegistroColumna get _columna => _cn.columna;
  Escala get _escala => _cn.escala;
  ConfigColumna get _config => _cn.config;
  Map<int, int> get _equipos => _cn.equipos;
  Map<int, String> get _notas => _todas[_c];
  Map<int, String> get _comentarios =>
      _coments.putIfAbsent(_columna.id, () => {});

  @override
  void initState() {
    super.initState();
    _cargarComentarios();
    db.leerAjuste(_claveRapidas).then((v) {
      if (mounted && v != null) setState(() => _verRapidas = v != '0');
    });
  }

  void _cargarComentarios() {
    final id = _columna.id;
    if (_coments.containsKey(id)) {
      _abrirComentario();
      return;
    }
    db.leerComentariosNota(id).then((m) {
      if (!mounted) return;
      setState(() {
        _coments[id] = m;
        if (_columna.id == id) _abrirComentario();
      });
    });
  }

  /// Notas rápidas (20 · 18 · 16…): el profesor decide si las ve.
  bool _verRapidas = true;
  static const _claveRapidas = 'registro_notas_rapidas';

  void _cambiarRapidas(bool ver) {
    setState(() => _verRapidas = ver);
    db.guardarAjuste(_claveRapidas, ver ? '1' : '0');
  }

  void _abrirComentario() {
    _coment.text = _coments[_columna.id]?[_e.id] ?? '';
    _verComentario = _coment.text.isNotEmpty;
  }

  /// Guarda el comentario si cambió (para todo el equipo si es en equipo).
  Future<void> _guardarComentario() async {
    final t = _coment.text.trim();
    if (t == (_comentarios[_e.id] ?? '')) return;
    final ids = [for (final m in _integrantes) m.id];
    final mapa = _comentarios;
    await db.guardarComentarioNota(_columna.id, ids, t);
    for (final id in ids) {
      if (t.isEmpty) {
        mapa.remove(id);
      } else {
        mapa[id] = t;
      }
    }
  }

  Estudiante get _e => widget.estudiantes[_i];
  bool get _equipo => _columna.enEquipo && _equipos[_e.id] != null;
  List<Estudiante> get _integrantes => _equipo
      ? widget.estudiantes
            .where((x) => _equipos[x.id] == _equipos[_e.id])
            .toList()
      : [_e];

  String? _actual() => _notas[widget.estudiantes[_i].id];

  /// Lo que se muestra al llegar a una celda: su nota (14.5 → 14,5).
  String _inicial() {
    _escribiendo = false;
    final a = _actual() ?? '';
    return _escala.numerica ? a.replaceAll('.', ',') : a;
  }

  @override
  void dispose() {
    _foco.dispose();
    _coment.dispose();
    _focoComent.dispose();
    super.dispose();
  }

  /// Guarda la nota de la celda actual. Devuelve false si no es válida.
  Future<bool> _escribir(String? valor) async {
    final esc = _escala;
    if (valor != null && esc.numerica) {
      final n = double.tryParse(valor.replaceAll(',', '.'));
      final min = esc.minimo ?? 0, max = esc.maximo ?? 20;
      if (n == null || n < min || n > max) {
        setState(
          () => _error =
              'Escribe una nota de ${mostrarNumero('$min')} a ${mostrarNumero('$max')}',
        );
        return false;
      }
      // Decimales y redondeo de la columna: 14,5 → 15 con «Normal».
      final cfg = _config;
      valor = numeroGuardado(
        redondear(n, cfg.decimales, cfg.redondeo),
        cfg.decimales,
      );
    }
    final mapa = _notas;
    for (final m in _integrantes) {
      await db.ponerNota(_columna.id, m.id, valor);
      if (valor == null) {
        mapa.remove(m.id);
      } else {
        mapa[m.id] = valor;
      }
    }
    if (mounted) setState(() => _texto = _inicial());
    return true;
  }

  Future<void> _guardar(String? valor) => _solo(() async {
    if (await _escribir(valor)) await _mover(1, cerrarAlFinal: true);
  });

  /// Hace una sola cosa a la vez.
  Future<void> _solo(Future<void> Function() accion) async {
    if (_ocupado) return;
    _ocupado = true;
    try {
      await accion();
    } finally {
      _ocupado = false;
    }
  }

  /// «Guardar y seguir» y Enter. Si se borró la nota que había, la quita.
  Future<void> _seguir() => _texto.isNotEmpty
      ? _guardar(_texto)
      : _actual() != null
      ? _guardar(null)
      : _solo(() => _mover(1, cerrarAlFinal: true));

  /// Se escribió una nota distinta de la guardada.
  bool get _notaPendiente {
    if (!_escala.numerica || _texto.isEmpty) return false;
    final n = double.tryParse(_texto.replaceAll(',', '.'));
    final a = double.tryParse((_actual() ?? '').replaceAll(',', '.'));
    return n == null || n != a;
  }

  bool get _comentarioPendiente =>
      _coment.text.trim() != (_comentarios[_e.id] ?? '');

  /// Al cerrar: el comentario se guarda y por la nota escrita se pregunta.
  Future<void> _cerrar() => _solo(() async {
    if (_notaPendiente) {
      final guardar = await preguntar(
        context,
        titulo: '¿Guardar la nota $_texto?',
        texto: 'La escribiste, pero todavía no la guardaste.',
        accion: 'Guardar',
        cancelar: 'No guardar',
        icono: KipuIcono.notas,
      );
      if (guardar == null || !mounted) return;
      if (guardar && !await _escribir(_texto)) return;
    }
    await _guardarComentario();
    if (mounted) Navigator.pop(context);
  });

  /// Si se escribió una nota distinta y se mueve con las flechas, se guarda.
  Future<bool> _guardarEscrito() async {
    if (!_notaPendiente) return true;
    return _escribir(_texto);
  }

  bool _hayOtro(int paso) {
    var j = _i + paso;
    final eq = _equipo ? _equipos[_e.id] : null;
    while (eq != null &&
        j >= 0 &&
        j < widget.estudiantes.length &&
        _equipos[widget.estudiantes[j].id] == eq) {
      j += paso;
    }
    return j >= 0 && j < widget.estudiantes.length;
  }

  /// ▲ ▼: estudiante anterior o siguiente en la misma columna.
  Future<void> _mover(int paso, {bool cerrarAlFinal = false}) async {
    if (!await _guardarEscrito()) return;
    // El comentario se guarda también al pasar de estudiante sin nota.
    await _guardarComentario();
    if (!mounted) return;
    var j = _i + paso;
    // En equipo se salta a los integrantes del mismo equipo.
    final eq = _equipo ? _equipos[_e.id] : null;
    while (eq != null &&
        j >= 0 &&
        j < widget.estudiantes.length &&
        _equipos[widget.estudiantes[j].id] == eq) {
      j += paso;
    }
    if (j < 0) return;
    if (j >= widget.estudiantes.length) {
      if (cerrarAlFinal) Navigator.pop(context);
      return;
    }
    setState(() {
      _i = j;
      _texto = _inicial();
      _error = null;
      _abrirComentario();
    });
  }

  /// ◄ ►: columna anterior o siguiente con el mismo estudiante.
  Future<void> _cambiarColumna(int paso) async {
    final k = _c + paso;
    if (k < 0 || k >= widget.columnas.length) return;
    if (!await _guardarEscrito()) return;
    await _guardarComentario();
    if (!mounted) return;
    setState(() {
      _c = k;
      _texto = _inicial();
      _error = null;
      _cargarComentarios();
    });
  }

  void _tecla(String t) => setState(() {
    _error = null;
    if (!_escribiendo && t != '⌫' && t != ',') _texto = '';
    _escribiendo = true;
    if (t == '⌫') {
      if (_texto.isNotEmpty) _texto = _texto.substring(0, _texto.length - 1);
    } else if (t == ',') {
      if (!_texto.contains(',') && _texto.isNotEmpty) _texto += ',';
    } else if (_texto.length < 5) {
      _texto += t;
    }
  });

  KeyEventResult _teclado(FocusNode _, KeyEvent ev) {
    if (ev is! KeyDownEvent && ev is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // Lo que se escribe en el comentario no va a la nota.
    if (_focoComent.hasFocus) return KeyEventResult.ignored;
    final k = ev.logicalKey;
    final ch = ev.character ?? '';
    final esc = _escala;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      if (esc.numerica) {
        _seguir();
      }
      return KeyEventResult.handled;
    }
    final flechas = {
      LogicalKeyboardKey.arrowDown: () => _solo(() => _mover(1)),
      LogicalKeyboardKey.arrowUp: () => _solo(() => _mover(-1)),
      LogicalKeyboardKey.arrowRight: () => _solo(() => _cambiarColumna(1)),
      LogicalKeyboardKey.arrowLeft: () => _solo(() => _cambiarColumna(-1)),
    };
    final f = flechas[k];
    if (f != null) {
      f();
      return KeyEventResult.handled;
    }
    if (esc.numerica) {
      if (k == LogicalKeyboardKey.backspace) {
        _tecla('⌫');
      } else if (ch == ',' || ch == '.') {
        _tecla(',');
      } else if (RegExp(r'^\d$').hasMatch(ch)) {
        _tecla(ch);
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    // Letras: 1, 2, 3… eligen el valor en su orden.
    final n = int.tryParse(ch);
    if (n != null && n >= 1 && n <= esc.valores.length) {
      _guardar(esc.valores[n - 1].codigo);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Notas rápidas para escalas numéricas: 20 · 18 · 16 · 14 · 12 · 11 · 10.
  List<String> _rapidas(Escala e) {
    final lo = e.minimo ?? 0, hi = e.maximo ?? 20;
    final l = <double>[
      for (final f in const [1.0, .9, .8, .7, .6]) lo + (hi - lo) * f,
      ?e.aprueba,
      lo + (hi - lo) * .5,
    ];
    final r = <String>[];
    for (final n in l) {
      final t = numeroGuardado(n.roundToDouble(), 0);
      if (!r.contains(t)) r.add(t);
    }
    return r;
  }

  /// Color elegido para esa nota (Colores del registro), si hay.
  Color? _colorNota(String texto) {
    final n = double.tryParse(texto.replaceAll(',', '.'));
    if (n == null) return null;
    final c = coloresNotas.value.colorDe(n, _escala);
    return c == null ? null : Color(c);
  }

  /// Nivel que corresponde a la nota que se está escribiendo.
  ValorEscala? _nivelDe(String texto, Escala e) {
    final n = double.tryParse(texto.replaceAll(',', '.'));
    if (n == null) return null;
    for (final v in e.valores) {
      if (v.desde != null && n >= v.desde!) return v;
    }
    return null;
  }

  /// PC o tablet horizontal con poca altura: todo más compacto para que la
  /// hoja entre sin desplazarse. En celular se desliza sin barra visible.
  bool get compacto {
    final t = MediaQuery.sizeOf(context);
    return t.width >= 600 && t.height < 820;
  }

  /// Flechas alrededor del valor: ▲ ▼ estudiante, ◄ ► columna.
  Widget _cruceta(Widget centro) {
    final base = widget.colores.calculadas;
    const apagado = Color(0xFFD4D6E2);
    Widget lado(int paso) {
      final k = _c + paso;
      final activo = k >= 0 && k < widget.columnas.length;
      final otra = activo ? widget.columnas[k].columna.codigo : '';
      return SizedBox(
        width: 46,
        child: Tooltip(
          message: activo
              ? (paso < 0 ? 'Columna anterior · $otra' : 'Columna siguiente · $otra')
              : (paso < 0 ? 'Es la primera columna' : 'Es la última columna'),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: activo ? () => _solo(() => _cambiarColumna(paso)) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  KipuIcon(
                    paso < 0 ? KipuIcono.izquierda : KipuIcono.derecha,
                    size: 26,
                    color: activo ? base : apagado,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    otra,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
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

    Widget vertical(int paso) {
      final activo = _hayOtro(paso);
      return Tooltip(
        message: paso < 0 ? 'Estudiante anterior' : 'Estudiante siguiente',
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: activo ? () => _solo(() => _mover(paso)) : null,
          child: SizedBox(
            height: compacto ? 24 : 34,
            child: Center(
              child: KipuIcon(
                paso < 0 ? KipuIcono.arriba : KipuIcono.abajo,
                size: 26,
                color: activo ? base : apagado,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        lado(-1),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [vertical(-1), centro, vertical(1)],
          ),
        ),
        lado(1),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final col = _columna;
    final esc = _escala;
    final base = widget.colores.calculadas;
    final total = widget.estudiantes.length;
    final conNota = widget.estudiantes.where((e) => _notas[e.id] != null).length;
    final antes = _actual();
    final siguiente = _i + 1 < total ? widget.estudiantes[_i + 1] : null;
    final subtitulo = [
      col.codigo,
      if ((col.tema ?? '').isNotEmpty) col.tema!,
      escalaCorta(esc),
    ].join(' · ');

    Widget contenido;
    if (esc.numerica) {
      final nivel = _nivelDe(_texto, esc);
      Widget n(String t, {String? ver}) => _Tecla(
        alto: compacto ? 44 : 50,
        onTap: () => _tecla(t),
        child: Text(
          ver ?? t,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
        ),
      );
      contenido = Column(
        children: [
          _cruceta(
          Container(
            height: compacto ? 62 : 78,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: _error == null
                  ? Color.lerp(base, Colors.white, .9)
                  : const Color(0xFFFCE8EB),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const SizedBox(width: 40),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _texto.isEmpty ? ' ' : _texto,
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w700,
                          color: _error == null
                              ? (_colorNota(_texto) ??
                                    widget.colores.tintaCabecera)
                              : _rojo,
                        ),
                      ),
                      Container(width: 2, height: 36, color: base),
                    ],
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: _texto.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar',
                          onPressed: () => setState(() {
                            _texto = '';
                            _escribiendo = true;
                            _error = null;
                          }),
                          icon: const KipuIcon(
                            KipuIcono.cerrar,
                            size: 18,
                            color: KipuColores.gris,
                          ),
                        ),
                ),
              ],
            ),
          ),
          ),
          SizedBox(
            height: compacto ? 22 : 28,
            child: Center(
              child: Text(
                _error ??
                    (nivel != null
                        ? nivel.descripcion
                        : (antes != null
                              ? 'Nota actual: ${mostrarNumero(antes)}'
                              : (_verRapidas ? 'Escribe la nota o elige una rápida' : 'Escribe la nota'))),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: nivel != null && _error == null
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: _error != null
                      ? _rojo
                      : (nivel != null ? Color(nivel.color) : KipuColores.gris),
                ),
              ),
            ),
          ),
          // Un toque guarda y pasa al siguiente. Caben a lo ancho,
          // sin barra de desplazamiento.
          if (_verRapidas)
            SizedBox(
              height: compacto ? 34 : 38,
              child: Row(
                children: [
                  Tooltip(
                    message: 'Ocultar notas rápidas',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _cambiarRapidas(false),
                      child: Ink(
                        width: 34,
                        decoration: BoxDecoration(
                          color: KipuColores.fondo,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Center(
                          child: KipuIcon(
                            KipuIcono.cerrar,
                            size: 14,
                            color: KipuColores.gris,
                          ),
                        ),
                      ),
                    ),
                  ),
                  for (final r in _rapidas(esc))
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _guardar(r),
                          child: Ink(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFE6E7F0)),
                            ),
                            child: Center(
                              child: Text(
                                r,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _colorNota(r) ??
                                      (_nivelDe(r, esc) == null
                                          ? KipuColores.tinta
                                          : Color(_nivelDe(r, esc)!.color)),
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
          if (!_verRapidas)
            Align(
              alignment: Alignment.center,
              child: TextButton.icon(
                onPressed: () => _cambiarRapidas(true),
                icon: KipuIcon(KipuIcono.estrella, size: 16, color: base),
                label: Text(
                  'Mostrar notas rápidas',
                  style: TextStyle(fontSize: 13, color: base),
                ),
              ),
            ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: compacto ? 6 : 8,
            crossAxisSpacing: 8,
            childAspectRatio: compacto ? 3.0 : 1.9,
            children: [
              n('1'),
              n('2'),
              n('3'),
              _Tecla(
                alto: compacto ? 44 : 50,
                onTap: () => _tecla('⌫'),
                child: const Tooltip(
                  message: 'Borrar la última cifra',
                  child: KipuIcon(
                    KipuIcono.deshacer,
                    size: 22,
                    color: KipuColores.gris,
                  ),
                ),
              ),
              n('4'),
              n('5'),
              n('6'),
              n(','),
              n('7'),
              n('8'),
              n('9'),
              n('0'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Tecla(
                  alto: compacto ? 44 : 50,
                  onTap: () => _guardar(null),
                  child: const Text(
                    'Dejar vacía',
                    style: TextStyle(fontSize: 14, color: KipuColores.gris),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _Tecla(
                  alto: compacto ? 44 : 50,
                  fondo: base,
                  onTap: _seguir,
                  child: Text(
                    _hayOtro(1) ? 'Guardar y seguir' : 'Guardar y terminar',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    } else {
      final actual = _actual();
      contenido = Column(
        children: [
          _cruceta(
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: esSiNo(esc) ? 2.3 : 1.9,
            children: [
              for (var k = 0; k < esc.valores.length; k++)
                _BotonValor(
                  valor: esc.valores[k],
                  primero: k == 0,
                  elegido: actual == esc.valores[k].codigo,
                  atajo: k + 1,
                  onTap: () => _guardar(esc.valores[k].codigo),
                ),
            ],
          ),
          ),
          const SizedBox(height: 10),
          _Tecla(
            alto: 46,
            onTap: () => _guardar(null),
            child: const Text(
              'Dejar vacía',
              style: TextStyle(color: KipuColores.gris),
            ),
          ),
        ],
      );
    }

    final comentario = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_verComentario)
          Align(
            alignment: Alignment.centerLeft,
            child: _BotonSuave(
              KipuIcono.apuntes,
              'Agregar comentario',
              ColorAccion.agregar,
              () {
                setState(() => _verComentario = true);
                _focoComent.requestFocus();
              },
            ),
          )
        else ...[
          TextField(
            controller: _coment,
            focusNode: _focoComent,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Comentario (opcional)',
              hintText: 'Se guarda junto con la nota',
              suffixIcon: _coment.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Quitar comentario',
                      onPressed: () => setState(() => _coment.clear()),
                      icon: const KipuIcon(
                        KipuIcono.cerrar,
                        size: 16,
                        color: KipuColores.gris,
                      ),
                    ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in _frases)
                ActionChip(
                  label: Text(f, style: const TextStyle(fontSize: 12.5)),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: KipuColores.fondo,
                  side: BorderSide.none,
                  onPressed: () => setState(() {
                    final t = _coment.text.trim();
                    _coment.text = t.isEmpty
                        ? f
                        : (t.contains(f) ? t : '$t · $f');
                  }),
                ),
            ],
          ),
        ],
      ],
    );

    return PopScope(
      canPop: !_notaPendiente && !_comentarioPendiente,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _cerrar();
      },
      child: Focus(
      focusNode: _foco,
      autofocus: true,
      onKeyEvent: _teclado,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _CabezaHoja(
                  avatar: _equipo ? null : AvatarEstudiante(_e, tam: 48),
                  icono: _equipo ? KipuIcono.equipo : null,
                  color: base,
                  titulo: _equipo
                      ? 'Equipo ${_equipos[_e.id]}'
                      : '${tituloNombre(_e.apellidos)}, ${tituloNombre(_e.nombres).split(' ').first}',
                  subtitulo: _equipo
                      ? '$subtitulo\n${_integrantes.map((x) => tituloNombre(x.nombres).split(' ').first).join(', ')}'
                      : subtitulo,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Avance de la columna.
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : conNota / total,
                    minHeight: 6,
                    backgroundColor: KipuColores.fondo,
                    color: base,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                widget.columnas.length > 1
                    ? '${_i + 1} de $total · $conNota con nota · col. ${_c + 1}/${widget.columnas.length}'
                    : '${_i + 1} de $total · $conNota con nota',
                style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
              ),
            ],
          ),
          SizedBox(height: compacto ? 8 : 14),
          contenido,
          const SizedBox(height: 6),
          comentario,
          if (siguiente != null && !_equipo)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Siguiente · ${tituloNombre(siguiente.apellidos)}, ${tituloNombre(siguiente.nombres).split(' ').first}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
              ),
            ),
        ],
      ),
    ),
    );
  }
}

class _BotonValor extends StatelessWidget {
  final ValorEscala valor;
  final bool primero;
  final bool elegido;
  final int atajo;
  final VoidCallback onTap;
  const _BotonValor({
    required this.valor,
    required this.primero,
    required this.elegido,
    required this.atajo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = Color(valor.color);
    final fondo = primero ? c : Color.lerp(c, Colors.white, .87)!;
    final texto = primero ? Colors.white : c;
    return Material(
      color: fondo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: elegido
            ? const BorderSide(color: KipuColores.tinta, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      valor.codigo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: valor.codigo.length > 3 ? 20 : 30,
                        fontWeight: FontWeight.w600,
                        color: texto,
                        height: 1,
                      ),
                    ),
                  ),
                  Text(
                    '$atajo',
                    style: TextStyle(
                      fontSize: 12,
                      color: texto.withValues(alpha: .55),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              if (valor.descripcion.isNotEmpty)
                Text(
                  valor.descripcion,
                  style: TextStyle(
                    fontSize: 13,
                    color: texto.withValues(alpha: .85),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// Columnas

Future<void> _formColumna(
  BuildContext context, {
  required int cursoId,
  required int periodo,
  required List<Escala> escalas,
  required String escalaDefecto,
  required ColoresRegistro colores,
  List<RegistroColumna> columnas = const [],
  RegistroColumna? columna,
  required List<GrupoEquipos> grupos,
  List<Competencia> competencias = const [],
  String competencia = '',
}) => _hoja(
  context,
  _FormColumna(
    competencias: competencias,
    competencia: competencia,
    grupos: grupos,
    cursoId: cursoId,
    periodo: periodo,
    escalas: escalas,
    escalaDefecto: escalaDefecto,
    colores: colores,
    columnas: columnas,
    columna: columna,
  ),
);

class _FormColumna extends StatefulWidget {
  final int cursoId;
  final int periodo;
  final List<Escala> escalas;
  final String escalaDefecto;
  final ColoresRegistro colores;

  /// Las columnas del periodo: para el código libre y la recuperación.
  final List<RegistroColumna> columnas;
  final RegistroColumna? columna;
  final List<GrupoEquipos> grupos;

  /// Registro CNEB: competencias del curso, para elegir de cuál es evidencia.
  final List<Competencia> competencias;

  /// La que se propone en una columna nueva.
  final String competencia;

  const _FormColumna({
    this.competencias = const [],
    this.competencia = '',
    required this.grupos,
    required this.cursoId,
    required this.periodo,
    required this.escalas,
    required this.escalaDefecto,
    required this.colores,
    this.columnas = const [],
    this.columna,
  });

  @override
  State<_FormColumna> createState() => _FormColumnaState();
}

class _FormColumnaState extends State<_FormColumna> {
  /// Cómo se evalúa: 'mano', 'instrumento', 'asistencia', 'participacion'
  /// (o 'calculada' en columnas que ya existían).
  late String _modo = switch (widget.columna?.tipo) {
    null || 'nota' => 'mano',
    final t => t,
  };
  String get _tipo =>
      _modo == 'mano' || _modo == 'instrumento' ? 'nota' : _modo;
  ConfigColumna _cfg = const ConfigColumna();
  Calculo get _calculo => _cfg.calculo ?? const Calculo();

  /// El código se va sugiriendo solo hasta que el docente lo cambie.
  late bool _codigoAuto = widget.columna == null;
  late final _codigo = TextEditingController(
    text: widget.columna?.codigo ?? _codigoSugerido(),
  );

  Escala get _escalaActual => widget.escalas.firstWhere(
    (e) => e.id == _escala,
    orElse: () => widget.escalas.first,
  );

  Escala? get _letras => widget.escalas
      .where((e) => !e.numerica && e.valores.length > 2)
      .firstOrNull;

  /// Columnas de notas del periodo que esta puede recuperar.
  List<RegistroColumna> get _recuperables => [
    for (final c in widget.columnas)
      if (c.tipo == 'nota' && c.id != widget.columna?.id) c,
  ];

  bool get _masOpcionesAbiertas =>
      _enEquipo ||
      _cfg.recupera != null ||
      _cfg.bloqueada ||
      _cfg.ocultaEnDescarga ||
      _cfg.decimales != _defecto.decimales ||
      _cfg.redondeo != _defecto.redondeo;

  /// Decimales y redondeo por defecto (de la configuración académica).
  ConfigColumna _defecto = const ConfigColumna();

  String _codigoSugerido() => codigoLibre(
    prefijoCodigo(_modo, instrumento: _ins?.tipo),
    [
      for (final c in widget.columnas)
        if (c.id != widget.columna?.id) c.codigo,
    ],
  );

  void _cambiarModo(String m) => setState(() {
    _modo = m;
    // La calculada nueva propone nota numérica (0 a 20).
    if (m == 'calculada' &&
        widget.columna == null &&
        widget.escalas.any((e) => e.id == 'vigesimal')) {
      _escala = 'vigesimal';
    }
    if (_codigoAuto) _codigo.text = _codigoSugerido();
  });
  late final _tema = TextEditingController(text: widget.columna?.tema);
  final _criterio = TextEditingController();
  late String? _fecha =
      widget.columna?.fecha ??
      (widget.columna == null ? claveFecha(DateTime.now()) : null);
  late String _escala = widget.columna?.escala ?? widget.escalaDefecto;
  late bool _enEquipo = widget.columna?.enEquipo ?? false;
  late int? _grupo = widget.columna == null || !widget.columna!.enEquipo
      ? widget.grupos.lastOrNull?.id
      : grupoDe(widget.grupos, widget.columna!)?.id;
  String? _error;
  late List<GrupoEquipos> _grupos = widget.grupos;

  /// Ya se leyó la configuración guardada; antes no se puede guardar.
  bool _listo = false;

  /// Capacidades que escribió el docente en otras columnas: se vuelven a
  /// ofrecer.
  Map<String, Set<String>> _capsPropias = const {};

  /// Cómo estaba todo al abrir, para saber si hay cambios.
  String _antes = '';
  String _huella() => jsonEncode([
    _modo,
    _codigo.text.trim(),
    _tema.text.trim(),
    _fecha,
    _escala,
    _enEquipo,
    _grupo,
    _ins?.id,
    _cfg.aJson(),
  ]);

  Future<void> _preparar() async {
    final col = widget.columna;
    if (col != null) {
      await _cargarInstrumento(col.id);
      final c = await db.leerConfigColumna(col.id);
      if (!mounted) return;
      _cfg = c;
      _criterio.text = c.criterio;
    } else {
      // Las nuevas traen los decimales y el redondeo de Configuración
      // académica › Promedio y redondeo.
      final d = columnaPorDefecto(await db.leerAjuste(claveColumnaDefecto));
      if (!mounted) return;
      _defecto = d;
      _cfg = _cfg.copiar(
        decimales: d.decimales,
        redondeo: d.redondeo,
        mostrarLetra: d.mostrarLetra,
        competencia: widget.competencia,
      );
    }
    if (widget.competencias.isNotEmpty) {
      final propias = <String, Set<String>>{};
      for (final c in (await db.verConfigsColumnas().first).values) {
        if (c.capacidad.isEmpty ||
            (capacidadesCneb[c.competencia]?.contains(c.capacidad) ?? true)) {
          continue;
        }
        (propias[c.competencia] ??= {}).add(c.capacidad);
      }
      if (!mounted) return;
      _capsPropias = propias;
    }
    setState(() {
      _listo = true;
      _antes = _huella();
    });
  }

  @override
  void dispose() {
    _codigo.dispose();
    _tema.dispose();
    _criterio.dispose();
    super.dispose();
  }

  /// Arma equipos sin salir de la columna y elige los nuevos.
  Future<void> _armarEquipos() async {
    final est = await db.verEstudiantes(widget.cursoId).first;
    if (!mounted) return;
    await _editarEquipos(context, widget.cursoId, est, _grupos, widget.colores);
    final g = await db.verGruposEquipos(widget.cursoId).first;
    if (!mounted) return;
    setState(() {
      _grupos = g;
      if (!g.any((x) => x.id == _grupo)) _grupo = g.lastOrNull?.id;
    });
  }

  /// Instrumento elegido para la columna, el que tenía al abrir y, si en la
  /// biblioteca hay una versión editada de ese mismo instrumento, esa.
  Instrumento? _ins;
  Instrumento? _insOriginal;
  Instrumento? _insNuevo;

  @override
  void initState() {
    super.initState();
    _preparar();
  }

  Future<void> _cargarInstrumento(int columnaId) async {
    final ins = await db.instrumentoDeColumna(columnaId);
    if (ins == null) return;
    final bib = await db.leerBiblioteca();
    final nuevo = bib.where((x) => x.id == ins.id).firstOrNull;
    if (!mounted) return;
    setState(() {
      _ins = _insOriginal = ins;
      _modo = 'instrumento';
      _insNuevo =
          nuevo != null && jsonEncode(nuevo.aJson()) != jsonEncode(ins.aJson())
          ? nuevo
          : null;
    });
  }

  Future<void> _elegirInstrumento() async {
    await db.prepararBiblioteca();
    final bib = await db.leerBiblioteca();
    final carpetas = await db.leerCarpetas();
    // Agrupados por carpeta, en el orden de las carpetas.
    final grupos = <(String, List<Instrumento>)>[
      for (final c in carpetas)
        (c.nombre, [for (final i in bib) if (i.carpeta == c.id) i]),
      (
        'Sin carpeta',
        [
          for (final i in bib)
            if (!carpetas.any((c) => c.id == i.carpeta)) i,
        ],
      ),
    ];
    if (!mounted) return;
    final r = await showDialog<Object>(
      context: context,
      builder: (ctx) => DialogoKipu(
        icono: KipuIcono.rubrica,
        color: ColorAccion.subir,
        titulo: 'Instrumento de evaluación',
        subtitulo: 'Con qué calificas esta columna',
        ancho: 460,
        desplaza: false,
        contenido: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const Cuadrito(KipuIcono.notas, KipuColores.gris, tam: 32),
                title: const Text('Ninguno'),
                subtitle: const Text('Pones la nota a mano'),
                selected: _ins == null,
                onTap: () => Navigator.pop(ctx, 'ninguno'),
              ),
              for (final (nombre, lista) in grupos)
                if (lista.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
                    child: Text(
                      nombre.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11.5,
                        letterSpacing: .5,
                        fontWeight: FontWeight.w600,
                        color: KipuColores.gris,
                      ),
                    ),
                  ),
                  for (final i in lista)
                    ListTile(
                      leading: Cuadrito(iconoDe(i.tipo), KipuColores.morado, tam: 32),
                      title: Text(i.nombre),
                      subtitle: Text('${i.tipo.nombre} · ${i.resumen}'),
                      selected: _ins?.id == i.id,
                      onTap: () => Navigator.pop(ctx, i),
                    ),
                ],
              if (bib.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Tu biblioteca está vacía. Crea una rúbrica, lista de '
                    'cotejo o escala en Evaluación.',
                    style: TextStyle(color: KipuColores.gris),
                  ),
                ),
            ],
          ),
        acciones: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'evaluacion'),
            child: const Text('Crear o editar en Evaluación'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
    if (!mounted || r == null) return;
    if (r == 'evaluacion') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PantallaEvaluacion()),
      );
      return;
    }
    setState(() {
      _ins = r is Instrumento ? r : null;
      _insNuevo = null;
      final ins = _ins;
      if (ins != null && _tema.text.trim().isEmpty) _tema.text = ins.nombre;
      if (ins != null && ins.competencias.isNotEmpty) {
        // En el registro CNEB se respeta la competencia ya elegida.
        final cneb = widget.competencias.isNotEmpty;
        final suya = cneb
            ? ins.competencias
                  .where((c) => widget.competencias.any((x) => x.id == c))
                  .firstOrNull
            : ins.competencias.first;
        if (suya != null && !(cneb && _cfg.competencia.isNotEmpty)) {
          _cfg = _cfg.copiar(competencia: suya);
        }
      }
      if (_codigoAuto) _codigo.text = _codigoSugerido();
    });
  }

  /// Guarda el instrumento de la columna. Si se cambia por otro y ya había
  /// estudiantes evaluados, avisa porque esas marcas se pierden.
  Future<bool> _guardarInstrumento(int columnaId, bool nota) async {
    final ins = nota ? _ins : null;
    if (ins?.id == _insOriginal?.id &&
        (ins == null || identical(ins, _insOriginal))) {
      return true;
    }
    if (_insOriginal != null && ins?.id != _insOriginal!.id) {
      final marcas = await db.leerMarcas(columnaId);
      if (marcas.isNotEmpty && mounted) {
        final ok = await confirmar(
          context,
          '¿Cambiar el instrumento?',
          'Ya evaluaste a ${marcas.length} con «${_insOriginal!.nombre}». '
              'Esas marcas se borrarán; las notas puestas se quedan hasta '
              'que vuelvas a evaluar.',
          accion: 'Cambiar',
        );
        if (!ok) return false;
      }
    }
    await db.vincularInstrumento(columnaId, ins);
    return true;
  }

  Future<void> _guardar() async {
    final codigo = _codigo.text.trim();
    if (codigo.isEmpty) {
      setState(() => _error = 'Escribe un código corto, como F1 o T2');
      return;
    }
    // Las fórmulas y la recuperación buscan por código: no puede repetirse.
    if (codigo != widget.columna?.codigo &&
        widget.columnas.any(
          (c) =>
              c.id != widget.columna?.id &&
              c.codigo.toLowerCase() == codigo.toLowerCase(),
        )) {
      setState(() => _error = 'Ya hay una columna «$codigo» en este periodo');
      return;
    }
    if (_modo == 'instrumento' && _ins == null) {
      setState(() => _error = 'Elige el instrumento con el que vas a evaluar');
      return;
    }
    if (_modo == 'calculada' &&
        _calculo.tipo != TipoCalculo.formula &&
        _calculo.seleccion == Seleccion.manual &&
        _calculo.columnas.isEmpty) {
      setState(() => _error = 'Elige al menos una columna para calcular');
      return;
    }
    if (_modo == 'calculada' && _calculo.tipo == TipoCalculo.formula) {
      final err = validarFormula(_calculo.formula);
      if (err != null) {
        setState(() => _error = 'Fórmula: $err');
        return;
      }
    }
    final nota = _tipo == 'nota';
    final conEscala = tieneEscala(_tipo);
    final tema = _tema.text.trim();
    final datos = RegistroColumnasCompanion(
      cursoId: Value(widget.cursoId),
      periodo: Value(widget.periodo),
      codigo: Value(codigo),
      tema: Value(tema.isEmpty ? null : tema),
      fecha: Value(_fecha),
      tipo: Value(_tipo),
      escala: Value(conEscala ? _escala : null),
      enEquipo: Value(nota && _enEquipo),
      grupo: Value(nota && _enEquipo ? _grupo : null),
    );
    final conInstrumento = _modo == 'instrumento';
    // Las opciones que no aplican a este tipo no se guardan.
    var cfg = nota
        ? _cfg
        : _cfg.copiar(sinRecupera: true, bloqueada: false);
    if (_modo == 'calculada') cfg = cfg.copiar(calculo: _calculo);
    int id;
    if (widget.columna == null) {
      id = await db.crearColumna(datos.copyWith(orden: const Value(0)));
      if (conInstrumento) await db.vincularInstrumento(id, _ins);
    } else {
      id = widget.columna!.id;
      if (!await _guardarInstrumento(id, conInstrumento)) return;
      await db.editarColumna(id, datos);
    }
    await db.guardarConfigColumna(id, cfg);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.colores.calculadas;
    Widget etiqueta(String t) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        t,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: KipuColores.gris,
        ),
      ),
    );
    Widget tipo(
      String id,
      KipuIcono icono,
      String titulo,
      String detalle,
      Color color,
      double ancho,
    ) {
      final on = _modo == id;
      return SizedBox(
        width: ancho,
        child: GestureDetector(
            onTap: () => _cambiarModo(id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: on ? Color.lerp(base, Colors.white, .93) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: on ? base : const Color(0xFFE6E7F0),
                  width: 1.5,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Cuadrito(icono, color, tam: 34),
                  const SizedBox(height: 8),
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    detalle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: KipuColores.gris,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
      );
    }

    return _AvisaSiSale(
      cambios: _listo && _huella() != _antes,
      child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabezaHoja(
          icono: KipuIcono.columna,
          color: base,
          titulo: widget.columna == null ? 'Nueva columna' : 'Editar columna',
          subtitulo: widget.columna == null
              ? 'Elige cómo se llena y ponle un tema'
              : 'Cambia lo que necesites y guarda',
        ),
        if (widget.competencias.isNotEmpty) ...[
          etiqueta('¿De qué competencia es?'),
          _ElegirCompetencia(
            competencias: widget.competencias,
            elegida: _cfg.competencia,
            onTap: (id) => setState(() {
              if (id == _cfg.competencia) return;
              _cfg = _cfg.copiar(competencia: id, capacidad: '');
            }),
          ),
          if (capacidadesCneb[_cfg.competencia] case final caps?
              when _modo != 'calculada') ...[
            etiqueta('¿Qué capacidad evalúas? (opcional)'),
            _ElegirCapacidad(
              capacidades: {
                ...caps,
                ...?_capsPropias[_cfg.competencia],
                if (_cfg.capacidad.isNotEmpty) _cfg.capacidad,
              }.toList(),
              elegida: _cfg.capacidad,
              tono:
                  _coloresComp(widget.competencias)[_cfg.competencia] ??
                  _tonoOtras,
              onTap: (c) => setState(() => _cfg = _cfg.copiar(capacidad: c)),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _criterio,
              minLines: 1,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (v) =>
                  setState(() => _cfg = _cfg.copiar(criterio: v.trim())),
              decoration: const InputDecoration(
                labelText: 'Criterio de evaluación (opcional)',
                hintText: 'Ej. Explica con sus palabras y da un ejemplo',
              ),
            ),
          ],
        ],
        etiqueta('¿Cómo vas a evaluar?'),
        LayoutBuilder(
          builder: (context, caja) {
            final w = (caja.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                tipo('mano', KipuIcono.notas, 'Nota a mano',
                    'Escribes o tocas la nota', const Color(0xFF2F7BFF), w),
                tipo('instrumento', KipuIcono.rubrica, 'Con instrumento',
                    'Rúbrica, lista, escala o examen', const Color(0xFF8B5CF6), w),
                tipo('asistencia', KipuIcono.asistencia, 'Asistencia',
                    'Se llena sola con el % del periodo', const Color(0xFF12C27E), w),
                tipo('participacion', KipuIcono.participa, 'Participación',
                    'Sale de los + y − junto a los nombres', const Color(0xFFFF9500), w),
                tipo('calculada', KipuIcono.calculadora, 'Calculada',
                    'Promedio, nivel, suma o fórmula', const Color(0xFFFF3B7F), double.infinity),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 104,
              child: TextField(
                controller: _codigo,
                maxLength: 8,
                onChanged: (_) => setState(() {
                  _error = null;
                  _codigoAuto = false;
                }),
                decoration: const InputDecoration(
                  labelText: 'Código',
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _tema,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Tema (opcional)'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: KipuColores.morado.withValues(alpha: .45)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final f = await showDatePicker(
                context: context,
                initialDate: _fecha == null
                    ? DateTime.now()
                    : DateTime.parse(_fecha!),
                firstDate: DateTime(2020),
                lastDate: DateTime(2035),
              );
              if (f != null) setState(() => _fecha = claveFecha(f));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  KipuIcon(KipuIcono.calendario, size: 22, color: base),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _fecha == null
                          ? 'Sin fecha'
                          : toBeginningOfSentenceCase(
                              DateFormat(
                                "EEEE d 'de' MMMM",
                                'es_PE',
                              ).format(DateTime.parse(_fecha!)),
                            ),
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                  if (_fecha != null)
                    IconButton(
                      tooltip: 'Quitar fecha',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _fecha = null),
                      icon: const KipuIcon(
                        KipuIcono.cerrar,
                        size: 18,
                        color: KipuColores.gris,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (_modo == 'instrumento') ...[
          etiqueta('Instrumento de evaluación'),
          _TarjetaElegirInstrumento(
            ins: _ins,
            base: base,
            onTap: _elegirInstrumento,
            onQuitar: _ins == null
                ? null
                : () => setState(() {
                    _ins = null;
                    _insNuevo = null;
                  }),
          ),
          if (_insNuevo != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Editaste este instrumento en tu biblioteca después de '
                      'usarlo aquí.',
                      style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _ins = _insNuevo;
                      _insNuevo = null;
                    }),
                    child: const Text('Usar la versión nueva'),
                  ),
                ],
              ),
            ),
          if (widget.competencias.isEmpty && _cfg.competencia.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  const Text(
                    'Competencia: ',
                    style: TextStyle(fontSize: 13, color: KipuColores.gris),
                  ),
                  Expanded(
                    child: Text(
                      competenciaPorId(_cfg.competencia)?.nombre ??
                          _cfg.competencia,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Quitar competencia',
                    visualDensity: VisualDensity.compact,
                    onPressed: () =>
                        setState(() => _cfg = _cfg.copiar(competencia: '')),
                    icon: const KipuIcon(
                      KipuIcono.cerrar,
                      size: 16,
                      color: KipuColores.gris,
                    ),
                  ),
                ],
              ),
            ),
        ],
        if (_modo == 'asistencia')
          _NotaAyuda(
            base: base,
            texto:
                'Presente (P) y tarde (T) cuentan como asistencia; la falta '
                '(F) baja el %; la justificada (J) no cuenta. Usa las fechas '
                'del periodo si las configuraste en Académica.',
          ),
        if (_modo == 'participacion') ...[
          _NotaAyuda(
            base: base,
            texto:
                'Cada (+) que anotas junto al nombre suma y cada (−) resta. '
                'Se cuentan las del periodo.',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Participaciones (+) para la nota máxima',
                  style: TextStyle(fontSize: 14),
                ),
              ),
              _Contador(
                valor: _cfg.meta,
                color: base,
                onMenos: _cfg.meta > 1
                    ? () => setState(
                        () => _cfg = _cfg.copiar(meta: _cfg.meta - 1),
                      )
                    : null,
                onMas: () =>
                    setState(() => _cfg = _cfg.copiar(meta: _cfg.meta + 1)),
              ),
            ],
          ),
        ],
        if (tieneEscala(_tipo)) ...[
          etiqueta('Escala'),
          Row(
            children: [
              for (var k = 0; k < widget.escalas.length; k++) ...[
                if (k > 0) const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _escala = widget.escalas[k].id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _escala == widget.escalas[k].id
                            ? Color.lerp(base, Colors.white, .93)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _escala == widget.escalas[k].id
                              ? base
                              : const Color(0xFFE6E7F0),
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            escalaCorta(widget.escalas[k]),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            widget.escalas[k].numerica
                                ? 'Numérica'
                                : (esSiNo(widget.escalas[k])
                                      ? 'Sí / No'
                                      : 'Letras'),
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
              ],
            ],
          ),
          if (_modo == 'calculada')
            EditorCalculo(
              cursoId: widget.cursoId,
              periodo: widget.periodo,
              columnaId: widget.columna?.id,
              calculo: _calculo,
              cfg: _cfg,
              salida: _escalaActual,
              base: base,
              onCambio: (c) => setState(() => _cfg = _cfg.copiar(calculo: c)),
            ),
          if (_escalaActual.numerica && _letras != null) ...[
            const SizedBox(height: 10),
            _Interruptor(
              base: base,
              icono: KipuIcono.notas,
              titulo: 'Mostrar también la letra',
              detalle:
                  'La celda muestra «16 · A». Sirve con las dos normas.',
              valor: _cfg.mostrarLetra,
              onCambio: (v) =>
                  setState(() => _cfg = _cfg.copiar(mostrarLetra: v)),
            ),
          ],
          if (_modo != 'calculada') ...[
          etiqueta('Así se verá'),
          _VistaPrevia(
            escala: _escalaActual,
            letras: _cfg.mostrarLetra ? _letras : null,
            config: _cfg,
            modo: _modo,
            base: base,
          ),
          ],
          const SizedBox(height: 10),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              // Se abre sola si la columna ya usa alguna de estas opciones.
              key: ValueKey(_listo),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              initiallyExpanded: _masOpcionesAbiertas,
              tilePadding: const EdgeInsets.symmetric(horizontal: 4),
              childrenPadding: EdgeInsets.zero,
              title: const Text(
                'Más opciones',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Decimales, equipo, recuperación, bloqueo y descarga',
                style: TextStyle(fontSize: 12, color: KipuColores.gris),
              ),
              children: [
                if (_escalaActual.numerica) ...[
                  etiqueta('Decimales y redondeo'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final d in const [0, 1, 2])
                        ChoiceChip(
                          label: Text(
                            d == 0 ? 'Sin decimales' : '$d decimal${d > 1 ? 'es' : ''}',
                          ),
                          selected: _cfg.decimales == d,
                          showCheckmark: false,
                          selectedColor: Color.lerp(base, Colors.white, .85),
                          side: BorderSide(
                            color: _cfg.decimales == d ? base : _linea,
                          ),
                          onSelected: (_) => setState(
                            () => _cfg = _cfg.copiar(decimales: d),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final r in Redondeo.values)
                        ChoiceChip(
                          label: Text(r.nombre),
                          selected: _cfg.redondeo == r,
                          showCheckmark: false,
                          selectedColor: Color.lerp(base, Colors.white, .85),
                          side: BorderSide(
                            color: _cfg.redondeo == r ? base : _linea,
                          ),
                          onSelected: (_) => setState(
                            () => _cfg = _cfg.copiar(redondeo: r),
                          ),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 2),
                    child: Text(
                      'Ejemplo: ${ejemploRedondeo(_cfg.decimales, _cfg.redondeo)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: KipuColores.gris,
                      ),
                    ),
                  ),
                ],
                if (_tipo == 'nota') ...[
                  const SizedBox(height: 12),
                  _Interruptor(
                    base: base,
                    icono: KipuIcono.equipo,
                    titulo: 'En equipo',
                    detalle: 'Una nota por equipo para todos sus integrantes',
                    valor: _enEquipo,
                    onCambio: (v) => setState(() => _enEquipo = v),
                  ),
          if (_enEquipo) ...[
            etiqueta('¿Con qué equipos?'),
            if (_grupos.isEmpty)
              const Text(
                'Aún no armas equipos en este curso.',
                style: TextStyle(fontSize: 13, color: KipuColores.gris),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final g in _grupos.reversed)
                    ChoiceChip(
                      label: Text('${g.nombre} · ${g.cantidad} eq.'),
                      selected: g.id == _grupo,
                      showCheckmark: false,
                      selectedColor: base,
                      labelStyle: TextStyle(
                        color: g.id == _grupo
                            ? Colors.white
                            : KipuColores.tinta,
                        fontWeight: g.id == _grupo
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                      side: BorderSide(
                        color: g.id == _grupo ? base : const Color(0xFFE6E7F0),
                      ),
                      backgroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      onSelected: (_) => setState(() => _grupo = g.id),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: _BotonSuave(
                KipuIcono.equipo,
                'Armar equipos',
                ColorAccion.agregar,
                _armarEquipos,
              ),
            ),
          ],
                  etiqueta('Recuperación'),
                  DropdownButtonFormField<int?>(
                    initialValue: _recuperables.any((c) => c.id == _cfg.recupera)
                        ? _cfg.recupera
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Esta columna recupera a…',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Ninguna'),
                      ),
                      for (final c in _recuperables)
                        DropdownMenuItem<int?>(
                          value: c.id,
                          child: Text(
                            (c.tema ?? '').isEmpty
                                ? c.codigo
                                : '${c.codigo} · ${c.tema}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(
                      () => _cfg = v == null
                          ? _cfg.copiar(sinRecupera: true)
                          : _cfg.copiar(recupera: v),
                    ),
                  ),
                  if (_cfg.recupera != null) ...[
                    const SizedBox(height: 8),
                    _Interruptor(
                      base: base,
                      icono: KipuIcono.promedio,
                      titulo: 'Cuenta la nota más alta',
                      detalle: _cfg.recuperaMasAlta
                          ? 'Si sacó más en la recuperación, se ve esa nota.'
                          : 'La nota de recuperación reemplaza a la original.',
                      valor: _cfg.recuperaMasAlta,
                      onCambio: (v) => setState(
                        () => _cfg = _cfg.copiar(recuperaMasAlta: v),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _Interruptor(
                    base: base,
                    icono: KipuIcono.candado,
                    titulo: 'Bloquear',
                    detalle: 'Nadie cambia las notas por error hasta desbloquearla',
                    valor: _cfg.bloqueada,
                    onCambio: (v) =>
                        setState(() => _cfg = _cfg.copiar(bloqueada: v)),
                  ),
                ],
                const SizedBox(height: 10),
                _Interruptor(
                  base: base,
                  icono: KipuIcono.ojoCerrado,
                  titulo: 'No incluir en la descarga',
                  detalle: 'No sale en el PDF ni en el Excel del registro',
                  valor: _cfg.ocultaEnDescarga,
                  onCambio: (v) =>
                      setState(() => _cfg = _cfg.copiar(ocultaEnDescarga: v)),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ],
        // Junto al botón, para que se vea al tocarlo.
        if (_error != null)
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFCE8EB),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _error!,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: _rojo,
              ),
            ),
          ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.maybePop(context),
                child: const Text('Cancelar'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: base),
                onPressed: _listo ? _guardar : null,
                child: Text(
                  widget.columna == null ? 'Crear columna' : 'Guardar',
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

Future<void> _menuColumna(
  BuildContext context,
  RegistroColumna col,
  List<RegistroColumna> columnas, {
  ConfigColumna config = const ConfigColumna(),
  required List<GrupoEquipos> grupos,
  required List<Estudiante> estudiantes,
  required ColoresRegistro colores,
  required List<Escala> escalas,
  required String escalaDefecto,
  List<Competencia> competencias = const [],

  /// Registro CNEB: las columnas de su misma competencia, entre las que se
  /// mueve (ahí no hay columna fija a la derecha).
  List<RegistroColumna>? vecinas,
}) async {
  final base = colores.calculadas;
  final grupo = grupoDe(grupos, col);
  // Orden de pantalla: las libres y al final la fijada.
  final cneb = vecinas != null;
  final orden =
      vecinas ??
      [
        ...columnas.where((c) => !c.fijada),
        ...columnas.where((c) => c.fijada),
      ];
  final i = orden.indexWhere((c) => c.id == col.id);
  Widget opcion(
    KipuIcono icono,
    String texto,
    String accion,
    Color color, {
    bool peligro = false,
  }) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Cuadrito(icono, color, tam: 34),
        title: Text(
          texto,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: peligro ? _rojo : null,
          ),
        ),
        onTap: () => Navigator.pop(context, accion),
      );
  final accion = await _hoja<String>(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabezaHoja(
          icono: switch (col.tipo) {
            'nota' => KipuIcono.notas,
            'asistencia' => KipuIcono.asistencia,
            'participacion' => KipuIcono.participa,
            _ => KipuIcono.calculadora,
          },
          color: base,
          titulo: col.codigo,
          subtitulo: [
            if ((col.tema ?? '').isNotEmpty) col.tema!,
            if (cneb && config.criterio.isNotEmpty)
              'Criterio: ${config.criterio}',
            switch (col.tipo) {
              'nota' => 'Columna de notas',
              'asistencia' => 'Asistencia del periodo',
              'participacion' => 'Participación del periodo',
              _ => 'Columna calculada',
            },
          ].join(' · '),
        ),
        const SizedBox(height: 10),
        if (grupo != null)
          opcion(KipuIcono.equipo, 'Ver integrantes de los equipos', 'equipos',
              const Color(0xFF14AEEF)),
        opcion(KipuIcono.editar, 'Editar columna', 'editar', ColorAccion.editar),
        if (col.tipo == 'nota')
          opcion(
            KipuIcono.candado,
            config.bloqueada ? 'Desbloquear' : 'Bloquear para no cambiar notas',
            'bloquear',
            ColorAccion.mover,
          ),
        if (col.tipo == 'nota')
          opcion(
            KipuIcono.whatsapp,
            'Avisar a quienes no lo presentaron',
            'avisar',
            const Color(0xFF25A35A),
          ),
        if (!cneb) opcion(
          KipuIcono.chincheta,
          col.fijada ? 'Desfijar' : 'Fijar a la derecha',
          'fijar',
          ColorAccion.subir,
        ),
        if ((cneb || !col.fijada) && i > 0)
          opcion(KipuIcono.izquierda, 'Mover a la izquierda', 'izq',
              ColorAccion.copiar),
        if (i < orden.length - 1 &&
            (cneb || (!col.fijada && !orden[i + 1].fijada)))
          opcion(KipuIcono.derecha, 'Mover a la derecha', 'der',
              ColorAccion.agregar),
        opcion(KipuIcono.borrar, 'Eliminar columna', 'borrar', ColorAccion.borrar,
            peligro: true),
      ],
    ),
  );
  if (!context.mounted) return;
  switch (accion) {
    case 'editar':
      await _formColumna(
        context,
        cursoId: col.cursoId,
        periodo: col.periodo,
        escalas: escalas,
        escalaDefecto: escalaDefecto,
        competencias: competencias,
        colores: colores,
        columna: col,
        columnas: columnas,
        grupos: grupos,
      );
    case 'bloquear':
      await db.guardarConfigColumna(
        col.id,
        config.copiar(bloqueada: !config.bloqueada),
      );
    case 'avisar':
      final notas =
          (await db.verNotasRegistro(col.cursoId, col.periodo).first)[col.id] ??
          const <int, String>{};
      final (curso, _) = await db.cursoYColegio(col.cursoId);
      if (!context.mounted) return;
      bool tiene(Estudiante e) => (notas[e.id] ?? '').trim().isNotEmpty;
      await avisarTrabajo(
        context,
        curso: curso,
        columnaId: col.id,
        trabajo: (col.tema ?? '').trim().isEmpty ? col.codigo : col.tema!.trim(),
        sinNota: [
          for (final e in estudiantes)
            if (!tiene(e)) e,
        ],
        conNota: [
          for (final e in estudiantes)
            if (tiene(e)) e,
        ],
      );
    case 'equipos':
      await _hoja(
        context,
        _VerEquipos(
          grupo: grupo!,
          estudiantes: estudiantes,
          colores: colores,
          columna: col,
        ),
        ancho: 600,
      );
    case 'fijar':
      await db.fijarColumna(col, !col.fijada);
    case 'izq':
      await db.moverColumna(orden, i, -1);
    case 'der':
      await db.moverColumna(orden, i, 1);
    case 'borrar':
      if (await confirmar(
        context,
        '¿Eliminar la columna ${col.codigo}?',
        'Se borrarán también sus notas.',
      )) {
        await db.borrarColumna(col.id);
      }
  }
}

// Conducta

const _positivas = [
  (KipuIcono.participa, 'Participa'),
  (KipuIcono.corazon, 'Ayuda a un compañero'),
  (KipuIcono.equipo, 'Trabaja en equipo'),
  (KipuIcono.horario, 'Puntual'),
];
const _porMejorar = [
  (KipuIcono.mochila, 'No trae material'),
  (KipuIcono.charla, 'Interrumpe'),
  (KipuIcono.libro, 'Sin tarea'),
  (KipuIcono.celular, 'Usa el celular'),
];

Future<void> anotarConducta(
  BuildContext context,
  Estudiante e,
  ColoresRegistro colores,
) {
  final hoy = claveFecha(DateTime.now());
  // El chip de la cabecera y el total abren el historial de días anteriores.
  var historial = false;
  return _hoja(
    context,
    StatefulBuilder(
      builder: (ctx, ponerHistorial) => StreamBuilder<List<Conducta>>(
        stream: db.verConductas(e.id),
        builder: (ctx, snap) {
          final todas = snap.data ?? const <Conducta>[];
          final deHoy = todas.where((c) => c.fecha == hoy).toList();
          final p = deHoy.where((c) => c.positiva).length;
          final n = deHoy.length - p;
          Widget boton((KipuIcono, String) o, bool positiva) {
            final color = positiva ? _verde : _rojo;
            return Material(
              color: positiva
                  ? const Color(0xFFEEF9F4)
                  : const Color(0xFFFDF0F2),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => db.anotarConducta(e.id, hoy, positiva, o.$2),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      KipuIcon(o.$1, size: 22, color: color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          o.$2,
                          maxLines: 2,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: Color.lerp(color, Colors.black, .2),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          Widget grilla(List<(KipuIcono, String)> l, bool positiva) =>
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 3.2,
                children: [for (final o in l) boton(o, positiva)],
              );
          Widget titulo(String t, Color c) => Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Text(
              t,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: c,
              ),
            ),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CabezaHoja(
                avatar: AvatarEstudiante(e, tam: 48),
                color: colores.calculadas,
                titulo:
                    '${tituloNombre(e.apellidos)}, ${tituloNombre(e.nombres).split(' ').first}',
                subtitulo:
                    'Conducta · ${toBeginningOfSentenceCase(DateFormat("EEEE d 'de' MMMM", 'es_PE').format(DateTime.now()))}',
                cola: _ChipConducta(
                  conducta: (p, n),
                  ayuda: historial ? 'Ocultar historial' : 'Ver historial',
                  onTap: () => ponerHistorial(() => historial = !historial),
                ),
              ),
              titulo('Positivas', _verde),
              grilla(_positivas, true),
              titulo('Por mejorar', _rojo),
              grilla(_porMejorar, false),
              if (deHoy.isNotEmpty) ...[
                titulo('Anotado hoy · toca para quitar', KipuColores.gris),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in deHoy)
                      InputChip(
                        label: Text(c.motivo),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          color: c.positiva ? _verde : _rojo,
                        ),
                        backgroundColor: c.positiva
                            ? const Color(0xFFEEF9F4)
                            : const Color(0xFFFDF0F2),
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        deleteIcon: KipuIcon(
                          KipuIcono.cerrar,
                          size: 15,
                          color: c.positiva ? _verde : _rojo,
                        ),
                        onDeleted: () => db.borrarConducta(c.id),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Material(
                color: KipuColores.fondo,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: todas.length == deHoy.length
                      ? null
                      : () => ponerHistorial(() => historial = !historial),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'En total: +${todas.where((c) => c.positiva).length} · −${todas.where((c) => !c.positiva).length}. '
                            'Más adelante podrá volverse una nota del registro.',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: KipuColores.gris,
                            ),
                          ),
                        ),
                        if (todas.length != deHoy.length)
                          Text(
                            historial ? 'Ocultar' : 'Historial',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colores.calculadas,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (historial)
                _HistorialConducta(todas.where((c) => c.fecha != hoy)),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: colores.calculadas,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Listo'),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// Conducta de días anteriores, de la más reciente a la más antigua.
class _HistorialConducta extends StatelessWidget {
  final Iterable<Conducta> conductas;
  const _HistorialConducta(this.conductas);

  @override
  Widget build(BuildContext context) {
    final l = conductas.toList()..sort((a, b) => b.fecha.compareTo(a.fecha));
    final porDia = <String, List<Conducta>>{};
    for (final c in l) {
      (porDia[c.fecha] ??= []).add(c);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final MapEntry(key: fecha, value: delDia) in porDia.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 58,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        _fechaCorta(fecha),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: KipuColores.gris,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in delDia)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: c.positiva
                                  ? const Color(0xFFEEF9F4)
                                  : const Color(0xFFFDF0F2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              c.motivo,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: c.positiva ? _verde : _rojo,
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
  }
}

// Equipos

Future<void> _editarEquipos(
  BuildContext context,
  int cursoId,
  List<Estudiante> estudiantes,
  List<GrupoEquipos> grupos,
  ColoresRegistro colores,
) => _hoja(
  context,
  _Equipos(
    cursoId: cursoId,
    estudiantes: estudiantes,
    grupos: grupos,
    colores: colores,
  ),
  ancho: 600,
);

String _nombreCorto(Estudiante e) =>
    '${tituloNombre(e.apellidos)}, ${tituloNombre(e.nombres).split(' ').first}';

String _fechaCorta(String f) =>
    DateFormat('d MMM', 'es_PE').format(DateTime.parse(f)).replaceAll('.', '');

/// Equipos del curso: los de cada tema quedan guardados para volver a verlos
/// y para elegirlos en las columnas en equipo.
class _Equipos extends StatefulWidget {
  final int cursoId;
  final List<Estudiante> estudiantes;
  final List<GrupoEquipos> grupos;
  final ColoresRegistro colores;
  const _Equipos({
    required this.cursoId,
    required this.estudiantes,
    required this.grupos,
    required this.colores,
  });

  @override
  State<_Equipos> createState() => _EquiposState();
}

class _EquiposState extends State<_Equipos> {
  late var _grupos = [...widget.grupos];
  late final _usos = db.todasLasColumnas().then(
    (cs) => [
      for (final c in cs)
        if (c.cursoId == widget.cursoId && c.enEquipo) c,
    ],
  );

  // Editor: null = lista de equipos anteriores.
  GrupoEquipos? _editando;
  GrupoEquipos? _viendo;
  final _nombre = TextEditingController();
  final Map<int, int> _eq = {};
  int _cantidad = 4;
  String? _error;

  /// Cómo estaban los equipos al abrir el editor.
  String _antes = '';
  String _huella() => jsonEncode([
    _nombre.text.trim(),
    _cantidad,
    for (final e in widget.estudiantes) _eq[e.id],
  ]);
  bool get _cambios => _editando != null && _huella() != _antes;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _volver() async {
    if (_cambios && !await _salirSinGuardar(context)) return;
    if (!mounted) return;
    setState(() {
      final g = _editando!;
      _editando = null;
      if (_grupos.any((x) => x.id == g.id)) _viendo = g;
    });
  }

  Color get base => widget.colores.calculadas;

  void _editar(GrupoEquipos? g) => setState(() {
    final id = _grupos.fold(0, (a, x) => max(a, x.id)) + 1;
    _editando =
        g ??
        GrupoEquipos(
          id: id,
          nombre: '',
          creado: claveFecha(DateTime.now()),
          equipos: const {},
        );
    _viendo = null;
    _nombre.text = g?.nombre ?? '';
    _eq
      ..clear()
      ..addAll(g?.equipos ?? const {});
    _cantidad = max(g?.cantidad ?? 4, 2);
    _error = null;
    _antes = _huella();
  });

  void _alAzar() => setState(() {
    _error = null;
    final l = [...widget.estudiantes]..shuffle();
    _eq.clear();
    for (var i = 0; i < l.length; i++) {
      _eq[l[i].id] = i % _cantidad + 1;
    }
  });

  Future<void> _guardar() async {
    final g = _editando!;
    _eq.removeWhere((_, v) => v > _cantidad);
    if (_eq.isEmpty) {
      setState(
        () => _error = 'Pon a tus estudiantes en un equipo o toca «Al azar»',
      );
      return;
    }
    final nombre = _nombre.text.trim().isEmpty
        ? 'Equipos ${_fechaCorta(g.creado)}'
        : _nombre.text.trim();
    final nuevo = g.copiar(nombre: nombre, equipos: {..._eq});
    final i = _grupos.indexWhere((x) => x.id == g.id);
    _grupos = [..._grupos];
    if (i < 0) {
      _grupos.add(nuevo);
    } else {
      _grupos[i] = nuevo;
    }
    await db.guardarGruposEquipos(widget.cursoId, _grupos);
    setState(() {
      _editando = null;
      _viendo = nuevo;
    });
  }

  Future<void> _borrar(GrupoEquipos g) async {
    if (!await confirmar(
      context,
      '¿Eliminar "${g.nombre}"?',
      'Las notas no se borran. Las columnas que los usaban pasan a usar los '
          'equipos más nuevos.',
    )) {
      return;
    }
    _grupos = _grupos.where((x) => x.id != g.id).toList();
    await db.guardarGruposEquipos(widget.cursoId, _grupos);
    setState(() {
      _editando = null;
      _viendo = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_editando != null) {
      return _AvisaSiSale(cambios: _cambios, child: _editor());
    }
    if (_viendo != null) {
      return _VerEquipos(
        grupo: _viendo!,
        estudiantes: widget.estudiantes,
        colores: widget.colores,
        onAtras: () => setState(() => _viendo = null),
        onEditar: () => _editar(_viendo),
      );
    }
    return _lista();
  }

  Widget _lista() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _CabezaHoja(
        icono: KipuIcono.equipo,
        color: base,
        titulo: 'Equipos',
        subtitulo: 'Arma equipos por tema y elígelos en cada columna en equipo',
      ),
      const SizedBox(height: 16),
      if (_grupos.isEmpty)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: KipuColores.fondo,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Text(
            'Aún no hay equipos. Arma los primeros: quedan guardados con su '
            'tema para volver a verlos cuando quieras.',
            style: TextStyle(fontSize: 13.5, color: KipuColores.gris),
          ),
        )
      else ...[
        const Text(
          'Equipos guardados',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: KipuColores.gris,
          ),
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<RegistroColumna>>(
          future: _usos,
          builder: (context, snap) {
            final usos = snap.data ?? const <RegistroColumna>[];
            return Column(
              children: [
                for (final g in _grupos.reversed)
                  _TarjetaGrupo(
                    grupo: g,
                    usos: [
                      for (final c in usos)
                        if (grupoDe(_grupos, c)?.id == g.id) c,
                    ],
                    color: base,
                    onTap: () => setState(() => _viendo = g),
                  ),
              ],
            );
          },
        ),
      ],
      const SizedBox(height: 12),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: base,
          minimumSize: const Size(0, 50),
        ),
        onPressed: () => _editar(null),
        icon: const KipuIcon(KipuIcono.agregar, size: 20, color: Colors.white),
        label: const Text('Armar nuevos equipos'),
      ),
    ],
  );

  Widget _editor() {
    final g = _editando!;
    final nuevo = !_grupos.any((x) => x.id == g.id);
    final conteo = <int, int>{};
    for (final v in _eq.values) {
      if (v <= _cantidad) conteo[v] = (conteo[v] ?? 0) + 1;
    }
    final sinEquipo = widget.estudiantes
        .where((e) => _eq[e.id] == null || _eq[e.id]! > _cantidad)
        .length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabezaHoja(
          icono: KipuIcono.equipo,
          color: base,
          titulo: nuevo ? 'Nuevos equipos' : 'Editar equipos',
          subtitulo: 'Ponles el tema o la actividad para ubicarlos después',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _nombre,
          autofocus: nuevo,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Tema o actividad',
            hintText: 'Ej.: Exposición de enlaces químicos',
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          decoration: BoxDecoration(
            color: KipuColores.fondo,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Cantidad de equipos',
                  style: TextStyle(fontSize: 14),
                ),
              ),
              _Contador(
                valor: _cantidad,
                color: base,
                onMenos: _cantidad > 2
                    ? () => setState(() => _cantidad--)
                    : null,
                onMas: _cantidad < 12
                    ? () => setState(() => _cantidad++)
                    : null,
              ),
              const SizedBox(width: 10),
              _BotonSuave(
                KipuIcono.dado,
                'Al azar',
                const Color(0xFF8B5CF6),
                _alAzar,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var k = 1; k <= _cantidad; k++)
              _Pildora('Eq. $k · ${conteo[k] ?? 0}', _colorEquipo(k)),
            if (sinEquipo > 0)
              _Pildora('Sin equipo · $sinEquipo', KipuColores.gris),
          ],
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .4,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final e in widget.estudiantes)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      AvatarEstudiante(e, tam: 30),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _nombreCorto(e),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      DropdownButton<int>(
                        value: _eq[e.id] != null && _eq[e.id]! <= _cantidad
                            ? _eq[e.id]
                            : 0,
                        underline: const SizedBox(),
                        borderRadius: BorderRadius.circular(12),
                        items: [
                          const DropdownMenuItem(
                            value: 0,
                            child: Text(
                              'Sin equipo',
                              style: TextStyle(color: KipuColores.gris),
                            ),
                          ),
                          for (var k = 1; k <= _cantidad; k++)
                            DropdownMenuItem(
                              value: k,
                              child: Text(
                                'Equipo $k',
                                style: TextStyle(
                                  color: _colorEquipo(k),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() {
                          _error = null;
                          if (v == null || v == 0) {
                            _eq.remove(e.id);
                          } else {
                            _eq[e.id] = v;
                          }
                        }),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _error!,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: _rojo,
              ),
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            if (!nuevo) ...[
              IconButton.outlined(
                tooltip: 'Eliminar estos equipos',
                onPressed: () => _borrar(g),
                icon: const KipuIcon(KipuIcono.borrar, size: 21, color: _rojo),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: OutlinedButton(
                onPressed: _volver,
                child: const Text('Volver'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: base),
                onPressed: _guardar,
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

const _tonosEquipo = [
  Color(0xFF5B4BD6),
  Color(0xFF2557C7),
  Color(0xFF0E7A5F),
  Color(0xFFB8336C),
  Color(0xFFC25A16),
  Color(0xFF7A5A12),
  Color(0xFF14808F),
  Color(0xFFB3261E),
  Color(0xFF4B7A1E),
  Color(0xFF8A3FB0),
  Color(0xFF3F5673),
  Color(0xFF9C4A2F),
];

Color _colorEquipo(int k) => _tonosEquipo[(k - 1) % _tonosEquipo.length];

class _Pildora extends StatelessWidget {
  final String texto;
  final Color color;
  const _Pildora(this.texto, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: Color.lerp(color, Colors.white, .88),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    ),
  );
}

class _TarjetaGrupo extends StatelessWidget {
  final GrupoEquipos grupo;
  final List<RegistroColumna> usos;
  final Color color;
  final VoidCallback onTap;
  const _TarjetaGrupo({
    required this.grupo,
    required this.usos,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE6E7F0), width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              Cuadrito(KipuIcono.equipo, color, tam: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      grupo.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${grupo.cantidad} equipos · ${grupo.equipos.length} '
                      'estudiantes · ${_fechaCorta(grupo.creado)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: KipuColores.gris,
                      ),
                    ),
                    if (usos.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: [
                          for (final c in usos)
                            _Pildora(
                              '${c.codigo} · ${c.periodo}.° per.',
                              color,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const KipuIcon(
                KipuIcono.derecha,
                size: 18,
                color: KipuColores.gris,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Quiénes integran cada equipo de un grupo, para llamarlos en clase.
class _VerEquipos extends StatelessWidget {
  final GrupoEquipos grupo;
  final List<Estudiante> estudiantes;
  final ColoresRegistro colores;
  final RegistroColumna? columna;
  final VoidCallback? onAtras;
  final VoidCallback? onEditar;
  const _VerEquipos({
    required this.grupo,
    required this.estudiantes,
    required this.colores,
    this.columna,
    this.onAtras,
    this.onEditar,
  });

  @override
  Widget build(BuildContext context) {
    final porId = {for (final e in estudiantes) e.id: e};
    final col = columna;
    final sueltos = [
      for (final e in estudiantes)
        if (!grupo.equipos.containsKey(e.id)) e.id,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabezaHoja(
          icono: KipuIcono.equipo,
          color: colores.calculadas,
          titulo: grupo.nombre,
          subtitulo: [
            if (col != null) 'Columna ${col.codigo}',
            '${grupo.cantidad} equipos',
            'armados el ${_fechaCorta(grupo.creado)}',
          ].join(' · '),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, c) {
            final dos = c.maxWidth >= 400;
            final tarjetas = [
              // El 0 son los que todavía no tienen equipo.
              for (final MapEntry(key: k, value: ids) in [
                ...grupo.integrantes.entries,
                if (sueltos.isNotEmpty) MapEntry(0, sueltos),
              ])
                Container(
                  width: dos ? (c.maxWidth - 8) / 2 : c.maxWidth,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      k == 0 ? KipuColores.gris : _colorEquipo(k),
                      Colors.white,
                      .93,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        k == 0 ? 'Sin equipo' : 'Equipo $k',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: k == 0 ? KipuColores.gris : _colorEquipo(k),
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (final id in ids)
                        if (porId[id] != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                AvatarEstudiante(porId[id]!, tam: 24),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _nombreCorto(porId[id]!),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
            ];
            return Wrap(spacing: 8, runSpacing: 8, children: tarjetas);
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onAtras ?? () => Navigator.pop(context),
                child: Text(onAtras == null ? 'Cerrar' : 'Volver'),
              ),
            ),
            if (onEditar != null) ...[
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colores.calculadas,
                  ),
                  onPressed: onEditar,
                  child: const Text('Editar equipos'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

// Colores del registro

Future<void> _editarColores(
  BuildContext context,
  int cursoId,
  ColoresRegistro actuales,
) => _hoja(context, _Colores(cursoId: cursoId, actuales: actuales));

class _Colores extends StatefulWidget {
  final int cursoId;
  final ColoresRegistro actuales;
  const _Colores({required this.cursoId, required this.actuales});

  @override
  State<_Colores> createState() => _ColoresState();
}

class _ColoresState extends State<_Colores> {
  late var _c = widget.actuales;
  var _cn = coloresNotas.value;
  late final _antes = _huella();
  String _huella() => jsonEncode([_c.propios ? _c.aJson() : null, _cn.aTexto()]);

  @override
  void initState() {
    super.initState();
    _antes;
  }

  Future<void> _guardarNotas() async {
    coloresNotas.value = _cn;
    await db.guardarAjuste(claveColoresNotas, _cn.aTexto());
  }

  void _tramos(List<TramoColor> l) =>
      setState(() => _cn = ColoresNotas(activo: _cn.activo, tramos: l));

  /// Colores de las notas: 0–10 rojo, 11–13 naranja… (para todos los registros).
  Widget _seccionNotas() {
    final l = _cn.tramos;
    String n(double x) => mostrarNumero(numeroGuardado(x, 0));
    Widget fila(int i) {
      final t = l[i];
      final hasta = i + 1 < l.length ? l[i + 1].desde - 1 : 20.0;
      final puedeBajar = i > 0 && t.desde - 1 > l[i - 1].desde;
      final puedeSubir = i > 0 && t.desde + 1 <= hasta;
      Widget paso(KipuIcono ic, bool activo, int d) => IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: activo
            ? () => _tramos([
                for (var k = 0; k < l.length; k++)
                  k == i ? TramoColor(t.desde + d, t.color) : l[k],
              ])
            : null,
        icon: KipuIcon(
          ic,
          size: 18,
          color: activo ? KipuColores.tinta : const Color(0xFFD4D6E2),
        ),
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            PopupMenuButton<int>(
              tooltip: 'Cambiar color',
              onSelected: (c) => _tramos([
                for (var k = 0; k < l.length; k++)
                  k == i ? TramoColor(l[k].desde, c) : l[k],
              ]),
              itemBuilder: (_) => [
                for (final c in ColoresNotas.paleta)
                  PopupMenuItem(
                    value: c,
                    child: Container(
                      height: 26,
                      decoration: BoxDecoration(
                        color: Color(c),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
              ],
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Color(t.color),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Color(0xFFE3E4EE), spreadRadius: 1),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${n(t.desde)} a ${n(hasta)}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(t.color),
                ),
              ),
            ),
            if (i > 0) ...[
              const Text(
                'desde',
                style: TextStyle(fontSize: 12, color: KipuColores.gris),
              ),
              paso(KipuIcono.izquierda, puedeBajar, -1),
              SizedBox(
                width: 26,
                child: Text(
                  n(t.desde),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              paso(KipuIcono.derecha, puedeSubir, 1),
            ],
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Color de las notas',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Para todos los registros · rangos de 0 a 20; en otras '
                      'escalas se ajustan en proporción',
                      style: TextStyle(fontSize: 12, color: KipuColores.gris),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _cn.activo,
                onChanged: (v) => setState(
                  () => _cn = ColoresNotas(activo: v, tramos: _cn.tramos),
                ),
              ),
            ],
          ),
        ),
        if (_cn.activo) ...[
          for (var i = 0; i < l.length; i++) fila(i),
          Align(
            alignment: Alignment.centerRight,
            child: _BotonSuave(
              KipuIcono.deshacer,
              'Volver a los rangos de Kipu',
              ColorAccion.copiar,
              () => _tramos(ColoresNotas.tramosPorDefecto),
            ),
          ),
        ],
      ],
    );
  }
  late final _colegio = ColoresRegistro.delColegio(widget.actuales.base);

  ColoresRegistro _con({
    Color? cabecera,
    Color? nombres,
    Color? calculadas,
    Color? fijada,
  }) => ColoresRegistro(
    base: _c.base,
    cabecera: cabecera ?? _c.cabecera,
    nombres: nombres ?? _c.nombres,
    calculadas: calculadas ?? _c.calculadas,
    fijada: fijada ?? _c.fijada,
    propios: true,
  );

  Widget _muestra(int ancho, Color fondo, String texto, Color tinta) =>
      Expanded(
        flex: ancho,
        child: ColoredBox(
          color: fondo,
          child: Center(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: tinta,
              ),
            ),
          ),
        ),
      );

  Widget _fila(
    String titulo,
    String detalle,
    List<Color> opciones,
    Color actual,
    ValueChanged<Color> elegir,
  ) {
    // Cada color se queda en su sitio; solo se mueve la marca.
    // El color del curso puede repetir uno de la lista.
    final vistos = <int>{};
    final lista = opciones
        .where((c) => vistos.add(c.toARGB32()))
        .take(5)
        .toList();
    if (!lista.any((c) => c.toARGB32() == actual.toARGB32())) {
      lista[lista.length - 1] = actual;
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _linea)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  detalle,
                  style: const TextStyle(fontSize: 12, color: KipuColores.gris),
                ),
              ],
            ),
          ),
          for (final c in lista)
            GestureDetector(
              onTap: () => setState(() => elegir(c)),
              child: Container(
                width: 30,
                height: 30,
                margin: const EdgeInsets.only(left: 7),
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: c.toARGB32() == actual.toARGB32()
                          ? KipuColores.tinta
                          : const Color(0xFFE3E4EE),
                      spreadRadius: c.toARGB32() == actual.toARGB32() ? 2 : 1,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = _colegio;
    return _AvisaSiSale(
      cambios: _huella() != _antes,
      child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabezaHoja(
          icono: KipuIcono.paleta,
          color: _c.calculadas,
          titulo: 'Colores del registro',
          subtitulo: 'Solo para este curso',
        ),
        const SizedBox(height: 14),
        // Muestra de cómo queda la tabla.
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 40,
            child: Row(
              children: [
                _muestra(26, _c.nombres, 'Nombres', KipuColores.tinta),
                _muestra(26, _c.cabecera, 'F1 · F2', _c.tintaCabecera),
                _muestra(20, _c.calculadas, 'PROM', Colors.white),
                _muestra(20, _c.fijada, 'Fijada', Colors.white),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        _fila(
          'Cabecera',
          'Fila de códigos y temas',
          [
            g.cabecera,
            const Color(0xFFE2ECFD),
            const Color(0xFFE3F5EE),
            const Color(0xFFFCE3EE),
            const Color(0xFFFDE9DB),
            const Color(0xFFEFEFF4),
          ],
          _c.cabecera,
          (c) => _c = _con(cabecera: c),
        ),
        _fila(
          'Fondo de nombres',
          'Columna fija de la izquierda',
          [
            g.nombres,
            const Color(0xFFEEF3FE),
            const Color(0xFFF1FAF6),
            const Color(0xFFF7F7F9),
            Colors.white,
          ],
          _c.nombres,
          (c) => _c = _con(nombres: c),
        ),
        _fila(
          'Columnas calculadas',
          'Promedios',
          [
            g.calculadas,
            const Color(0xFF3D7BF0),
            const Color(0xFF16A37F),
            const Color(0xFFE5508E),
            const Color(0xFFF07A2D),
          ],
          _c.calculadas,
          (c) => _c = _con(calculadas: c),
        ),
        _fila(
          'Columna fijada',
          'La que queda a la derecha',
          [
            g.fijada,
            const Color(0xFF1E3A8A),
            const Color(0xFF0B5E49),
            const Color(0xFF8E1F4E),
            KipuColores.tinta,
          ],
          _c.fijada,
          (c) => _c = _con(fijada: c),
        ),
        if (_c.propios)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: _BotonSuave(
                KipuIcono.deshacer,
                'Volver a los colores del colegio',
                ColorAccion.copiar,
                () => setState(() => _c = _colegio),
              ),
            ),
          ),
        _seccionNotas(),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.maybePop(context),
                child: const Text('Cancelar'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _c.calculadas),
                onPressed: () async {
                  await db.guardarColoresRegistro(
                    widget.cursoId,
                    _c.propios ? _c : null,
                  );
                  await _guardarNotas();
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      ],
    ),
    );
  }
}


/// Muestra el instrumento elegido para una columna (o «Ninguno»).
class _TarjetaElegirInstrumento extends StatelessWidget {
  final Instrumento? ins;
  final Color base;
  final VoidCallback onTap;
  final VoidCallback? onQuitar;
  const _TarjetaElegirInstrumento({
    required this.ins,
    required this.base,
    required this.onTap,
    this.onQuitar,
  });

  @override
  Widget build(BuildContext context) {
    final i = ins;
    return Material(
      color: i == null ? Colors.white : Color.lerp(base, Colors.white, .93),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: i == null ? const Color(0xFFE6E7F0) : base,
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            children: [
              KipuIcon(
                i == null ? KipuIcono.notas : iconoDe(i.tipo),
                size: 24,
                color: base,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      i == null ? 'Ninguno: nota a mano' : i.nombre,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      i == null
                          ? 'Toca para usar una rúbrica, lista de cotejo o escala'
                          : '${i.tipo.nombre} · ${i.resumen}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: KipuColores.gris,
                      ),
                    ),
                  ],
                ),
              ),
              if (onQuitar != null)
                IconButton(
                  tooltip: 'Quitar instrumento',
                  onPressed: onQuitar,
                  icon: const KipuIcon(
                    KipuIcono.cerrar,
                    size: 18,
                    color: KipuColores.gris,
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: KipuIcon(
                    KipuIcono.flecha,
                    size: 18,
                    color: KipuColores.gris,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}


/// Texto de ayuda con fondo suave.
class _NotaAyuda extends StatelessWidget {
  final String texto;
  final Color base;
  const _NotaAyuda({required this.texto, required this.base});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
    decoration: BoxDecoration(
      color: Color.lerp(base, Colors.white, .92),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      texto,
      textAlign: TextAlign.justify,
      style: const TextStyle(fontSize: 13, height: 1.35),
    ),
  );
}

/// Opción con interruptor, con el mismo estilo que «En equipo».
class _Interruptor extends StatelessWidget {
  final Color base;
  final KipuIcono icono;
  final String titulo;
  final String detalle;
  final bool valor;
  final ValueChanged<bool> onCambio;
  const _Interruptor({
    required this.base,
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.valor,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE6E7F0), width: 1.5),
    ),
    child: Row(
      children: [
        KipuIcon(icono, size: 22, color: base),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              Text(
                detalle,
                style: const TextStyle(fontSize: 12, color: KipuColores.gris),
              ),
            ],
          ),
        ),
        Switch(
          value: valor,
          activeThumbColor: Colors.white,
          activeTrackColor: base,
          onChanged: onCambio,
        ),
      ],
    ),
  );
}

/// Cómo se verá la celda con la escala y las opciones elegidas.
class _VistaPrevia extends StatelessWidget {
  final Escala escala;
  final Escala? letras;
  final ConfigColumna config;
  final String modo;
  final Color base;
  const _VistaPrevia({
    required this.escala,
    required this.letras,
    required this.config,
    required this.modo,
    required this.base,
  });

  @override
  Widget build(BuildContext context) {
    final String valor;
    final String explicacion;
    if (modo == 'asistencia' || modo == 'participacion') {
      const pct = 85.0;
      valor = valorDePorcentaje(
        pct,
        escala,
        decimales: config.decimales,
        redondeo: config.redondeo,
      );
      explicacion = modo == 'asistencia'
          ? 'Ejemplo: asistió al 85 % de las clases.'
          : 'Ejemplo: tiene el 85 % de la meta de participaciones.';
    } else if (escala.numerica) {
      final hi = escala.maximo ?? 20;
      final crudo = hi * .775;
      valor = numeroGuardado(
        redondear(crudo, config.decimales, config.redondeo),
        config.decimales,
      );
      explicacion =
          'Ejemplo: ${crudo.toString().replaceAll('.', ',')} se guarda como '
          '${valor.replaceAll('.', ',')}.';
    } else {
      valor = escala.valores.length > 1
          ? escala.valores[1].codigo
          : escala.valores.first.codigo;
      explicacion = 'Ejemplo de una nota con esta escala.';
    }
    final letra = letras == null ? null : letraDeNumero(valor, escala, letras!);
    return Row(
      children: [
        Container(
          width: 92,
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE6E7F0), width: 1.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              VistaNota(valor, escala),
              if (letra != null) ...[
                const SizedBox(width: 4),
                Text(
                  letra,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: KipuColores.gris,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            explicacion,
            style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
          ),
        ),
      ],
    );
  }
}
