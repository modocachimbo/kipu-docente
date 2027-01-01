part of 'registro.dart';

// Registro CNEB: evidencias agrupadas por competencia, nivel de logro del
// periodo y conclusión descriptiva. Los datos están en data/registro_cneb.dart.

const _tonosComp = [
  Color(0xFF2F7BFF),
  Color(0xFF0FA47F),
  Color(0xFFF07A1A),
  Color(0xFF8B5CF6),
  Color(0xFFE0417F),
  Color(0xFF0E9BB8),
];
const _tonosTrans = [Color(0xFF5A6B95), Color(0xFF9A6B2F)];
const _tonoOtras = Color(0xFF7C7A90);

/// Color de cada competencia en la tabla.
Map<String, Color> _coloresComp(List<Competencia> l) {
  var c = 0, t = 0;
  return {
    for (final x in l)
      x.id: x.transversal
          ? _tonosTrans[t++ % _tonosTrans.length]
          : _tonosComp[c++ % _tonosComp.length],
  };
}

/// Lo que necesitan la tabla y la ventana del nivel de logro.
class _DatosCneb {
  final ModeloRegistro modelo;
  final Escala escala;
  final List<Competencia> comps;
  final Map<String, String> codigos;
  final Map<String, Color> tonos;
  final Map<String, List<RegistroColumna>> columnas;
  final PorCompetencia logros;
  final PorCompetencia conclusiones;
  final Desglose Function(String comp, Estudiante e) sugerir;

  const _DatosCneb({
    required this.modelo,
    required this.escala,
    required this.comps,
    required this.codigos,
    required this.tonos,
    required this.columnas,
    required this.logros,
    required this.conclusiones,
    required this.sugerir,
  });

  String? logro(String comp, Estudiante e) => logros[comp]?[e.id];
  String conclusion(String comp, Estudiante e) =>
      conclusiones[comp]?[e.id] ?? '';

  /// En inicio y todavía sin conclusión descriptiva.
  bool falta(String comp, Estudiante e) =>
      modelo.conclusiones &&
      enInicio(logro(comp, e), escala) &&
      conclusion(comp, e).isEmpty;
}

class _TablaCneb extends StatefulWidget {
  final bool ancho;
  final List<Estudiante> estudiantes;
  final List<Estudiante> todos;
  final _DatosCneb datos;

  /// Columnas que no son evidencia de ninguna competencia del curso.
  final List<RegistroColumna> otras;

  /// Niveles de logro de todos los periodos, para la vista del año.
  final Map<int, PorCompetencia> logrosAnio;
  final List<Competencia> compsAnio;
  final List<Periodo> periodos;
  final String nivel;
  final Future<void> Function(String competencia) onAgregar;
  final Future<void> Function(bool ver) onConclusiones;
  final int periodo;
  final ValueChanged<int> onPeriodo;
  final Map<int, Map<int, String>> notas;
  final Map<int, (int, int)> conducta;
  final ColoresRegistro colores;
  final Escala? Function(RegistroColumna) escalaDe;
  final Map<int, Instrumento> instrumentos;
  final Map<int, ConfigColumna> configs;
  final (String?, bool) Function(RegistroColumna, Estudiante) notaDe;
  final String? Function(RegistroColumna, String?) letraDe;
  final Map<int, Map<int, String>> comentarios;
  final ValueChanged<String> onNueva;
  final ValueChanged<Estudiante> onEstudiante;
  final ValueChanged<Estudiante> onConducta;
  final void Function(RegistroColumna, List<RegistroColumna>) onColumna;
  final void Function(Estudiante, RegistroColumna) onCelda;
  final void Function(Estudiante, Competencia) onLogro;
  final ValueChanged<Competencia> onCompetencia;
  final ValueChanged<Competencia> onSalon;
  final VoidCallback onModelo;
  final VoidCallback onLimpiar;

  const _TablaCneb({
    super.key,
    required this.ancho,
    required this.estudiantes,
    required this.todos,
    required this.datos,
    required this.otras,
    required this.logrosAnio,
    required this.compsAnio,
    required this.periodos,
    required this.nivel,
    required this.onAgregar,
    required this.onConclusiones,
    required this.periodo,
    required this.onPeriodo,
    required this.notas,
    required this.conducta,
    required this.colores,
    required this.escalaDe,
    required this.instrumentos,
    required this.configs,
    required this.notaDe,
    required this.letraDe,
    required this.comentarios,
    required this.onNueva,
    required this.onEstudiante,
    required this.onConducta,
    required this.onColumna,
    required this.onCelda,
    required this.onLogro,
    required this.onCompetencia,
    required this.onSalon,
    required this.onModelo,
    required this.onLimpiar,
  });

  @override
  State<_TablaCneb> createState() => _TablaCnebState();
}

class _TablaCnebState extends State<_TablaCneb> {
  /// 'todas', 'resumen', 'anio', 'otras' o el id de una competencia. En el celular
  /// empieza en la primera competencia para que todo entre en la pantalla.
  late String _vista = widget.ancho
      ? 'todas'
      : widget.datos.comps.firstOrNull?.id ?? 'todas';
  final _h = ScrollController();
  final _v = [ScrollController(), ScrollController()];
  bool _moviendo = false;

  @override
  void initState() {
    super.initState();
    for (final (i, c) in _v.indexed) {
      c.addListener(() {
        final otra = _v[1 - i];
        if (_moviendo || !otra.hasClients || otra.offset == c.offset) return;
        _moviendo = true;
        otra.jumpTo(c.offset);
        _moviendo = false;
      });
    }
  }

  @override
  void dispose() {
    _h.dispose();
    for (final c in _v) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _agregar(String id) async {
    await widget.onAgregar(id);
    if (mounted && !widget.ancho) _ver(id);
  }

  Future<void> _masCompetencias() async {
    final d = widget.datos;
    final id = await _agregarCompetencia(
      context,
      modelo: d.modelo,
      visibles: d.comps,
      nivel: widget.nivel,
    );
    if (id != null) await _agregar(id);
  }

  Future<void> _insertarConclusion() async {
    await widget.onConclusiones(true);
    if (!mounted) return;
    // En el celular la columna se ve al entrar a una competencia.
    if (!widget.datos.comps.any((c) => c.id == _vista)) {
      _ver(widget.ancho ? 'todas' : widget.datos.comps.first.id);
    }
  }

  Future<void> _quitarConclusion() async {
    final poner = widget.onConclusiones;
    await poner(false);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Columna oculta. Lo que escribiste no se borra.'),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => poner(true),
          ),
        ),
      );
  }

  void _ver(String v) {
    if (_h.hasClients) _h.jumpTo(0);
    setState(() => _vista = v);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, d = w.datos;
    // La vista elegida puede desaparecer al quitar una competencia.
    var vista = _vista;
    if (!{'todas', 'resumen', 'anio'}.contains(vista) &&
        !(vista == 'otras' && w.otras.isNotEmpty) &&
        !d.comps.any((c) => c.id == vista)) {
      vista = 'todas';
    }
    final anio = vista == 'anio';
    final resumen = vista == 'resumen' || anio;
    final comps = anio
        ? w.compsAnio
        : [
            for (final c in d.comps)
              if (vista == 'todas' || resumen || vista == c.id) c,
          ];
    // Periodo sin empezar: se eligen las competencias que se van a trabajar.
    final elegir = comps.isEmpty && !(vista == 'otras' && w.otras.isNotEmpty);
    final verOtras = w.otras.isNotEmpty && {'todas', 'otras'}.contains(vista);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _pestanas(vista),
        const SizedBox(height: 10),
        Expanded(
          child: elegir
              ? _EmpezarCneb(
                  periodo: w.periodos[w.periodo - 1].nombre,
                  competencias: d.modelo.lista,
                  codigos: d.codigos,
                  tonos: d.tonos,
                  onElegir: _agregar,
                )
              : LayoutBuilder(
                  builder: (context, caja) =>
                      _tabla(caja.maxWidth, comps, verOtras, resumen, anio),
                ),
        ),
      ],
    );
  }

  Widget _pestanas(String vista) {
    final w = widget, d = w.datos;
    final faltan = [
      for (final c in d.comps)
        for (final e in w.todos)
          if (d.falta(c.id, e)) 1,
    ].length;

    Widget pestana(
      String id,
      String texto,
      Color color, {
      String? ayuda,
      int aviso = 0,
    }) {
      final on = vista == id;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Tooltip(
          message: ayuda ?? texto,
          child: Material(
            color: on ? color : Colors.white,
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: () => _ver(id),
              child: Container(
                height: 40,
                constraints: BoxConstraints(maxWidth: w.ancho ? 190 : 150),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        texto,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: on ? Colors.white : color,
                        ),
                      ),
                    ),
                    if (aviso > 0) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: on ? Colors.white : _rojo,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$aviso',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: on ? _rojo : Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final lista = [
      pestana('todas', 'Todas', KipuColores.morado),
      pestana(
        'resumen',
        'Resumen',
        const Color(0xFFD6336C),
        ayuda: faltan == 0
            ? 'Solo los niveles de logro'
            : faltan == 1
            ? 'Falta 1 conclusión descriptiva'
            : 'Faltan $faltan conclusiones descriptivas',
        aviso: faltan,
      ),
      pestana(
        'anio',
        'Año',
        const Color(0xFF0E7C86),
        ayuda: 'Cómo avanza cada competencia en el año',
      ),
      for (final c in d.comps)
        pestana(
          c.id,
          w.ancho && d.comps.length <= 5
              ? '${d.codigos[c.id]} · ${c.corto}'
              : d.codigos[c.id]!,
          d.tonos[c.id]!,
          ayuda: c.nombre,
        ),
      if (w.otras.isNotEmpty)
        pestana(
          'otras',
          'Otras',
          _tonoOtras,
          ayuda: 'Columnas sin competencia',
        ),
      _BotonSumar(
        'Competencia',
        KipuColores.morado,
        'Agregar una competencia a este periodo',
        _masCompetencias,
      ),
      if (!d.modelo.conclusiones && d.comps.isNotEmpty) ...[
        const SizedBox(width: 8),
        _BotonSumar(
          'Conclusión',
          const Color(0xFFD6336C),
          'Insertar la columna de conclusión descriptiva',
          _insertarConclusion,
        ),
      ],
    ];
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: lista),
          ),
        ),
        const SizedBox(width: 8),
        _BotonBlanco(
          icono: KipuIcono.ajustes,
          color: ColorAccion.subir,
          tooltip: 'Modelo de registro',
          onTap: w.onModelo,
        ),
      ],
    );
  }

  Widget _tabla(
    double total,
    List<Competencia> comps,
    bool verOtras,
    bool resumen,
    bool anio,
  ) {
    final w = widget, d = w.datos, c = w.colores;
    final ancho = w.ancho;
    final nombreW = ancho ? 330.0 : 150.0;
    final filaH = ancho ? 58.0 : 54.0;
    final bandaH = ancho ? 40.0 : 44.0;
    final cabH = ancho ? 96.0 : 56.0;
    final notaW = ancho ? 104.0 : 58.0;
    final logroW = resumen
        ? max(
            anio
                ? w.periodos.length * (ancho ? 46.0 : 40.0)
                : (ancho ? 118.0 : 72.0),
            comps.isEmpty ? 0.0 : (total - nombreW) / comps.length,
          )
        : (ancho ? 112.0 : 66.0);
    final masW = ancho ? 56.0 : 38.0;
    final numeroDe = {for (final (i, e) in w.todos.indexed) e.id: i + 1};

    List<RegistroColumna> colsDe(Competencia x) =>
        resumen ? const [] : d.columnas[x.id] ?? const [];
    // Una sola competencia se estira para llenar la pantalla.
    double anchoMas(Competencia x) {
      if (resumen) return 0;
      final minimo = max(
        masW,
        (ancho ? 236 : 130) - logroW - colsDe(x).length * notaW,
      );
      return minimo;
    }

    // La conclusión va al final de cada competencia. En el celular solo al
    // ver una, para no alargar «Todas». Una sola llena la pantalla.
    double anchoConcl(Competencia x) {
      if (!d.modelo.conclusiones || resumen || (!ancho && comps.length != 1)) {
        return 0;
      }
      if (comps.length != 1) return 176;
      return max(
        ancho ? 280.0 : 200.0,
        total - nombreW - logroW - anchoMas(x) - colsDe(x).length * notaW,
      );
    }

    double anchoGrupo(Competencia x) =>
        colsDe(x).length * notaW + anchoMas(x) + logroW + anchoConcl(x);
    final otrasW = max(w.otras.length * notaW, ancho ? 208.0 : 124.0);

    Widget banda(String texto, Color color, double an, {String? ayuda}) =>
        Tooltip(
          message: ayuda ?? texto,
          child: Container(
            width: an,
            height: bandaH,
            color: color,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.centerLeft,
            child: Text(
              texto,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: ancho ? 13 : 11.5,
                height: 1.15,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        );

    // Fila de capacidades: solo si alguna nota tiene una elegida.
    List<(String, List<RegistroColumna>)> capsDe(Competencia x) =>
        porCapacidad(x.id, colsDe(x), w.configs);
    final conCap = comps.any((x) => capsDe(x).any((g) => g.$1.isNotEmpty));
    final capH = conCap ? (ancho ? 38.0 : 34.0) : 0.0;
    final altoCab = bandaH + capH + cabH;

    Widget capacidad(String texto, Color tono, double an) => Tooltip(
      message: texto,
      child: Container(
        width: an,
        height: capH,
        alignment: Alignment.centerLeft,
        padding: EdgeInsets.symmetric(horizontal: ancho ? 9 : 5),
        decoration: BoxDecoration(
          color: Color.lerp(tono, Colors.white, .8),
          border: const Border(
            right: BorderSide(color: Colors.white, width: 1.5),
          ),
        ),
        child: Text(
          texto,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: ancho ? 11.5 : 9.5,
            height: 1.15,
            fontWeight: FontWeight.w500,
            color: Color.lerp(tono, Colors.black, .45),
          ),
        ),
      ),
    );

    ColoresRegistro tonosDe(Color t) => ColoresRegistro.delColegio(t);

    Widget cabeceraNota(
      RegistroColumna col,
      Color tono,
      List<RegistroColumna> grupo,
    ) => _CabeceraColumna(
      columna: col,
      escala: w.escalaDe(col),
      instrumento: w.instrumentos[col.id],
      config: w.configs[col.id],
      colores: tonosDe(tono),
      ancho: notaW,
      compacta: !ancho,
      onTap: () => w.onColumna(col, grupo),
    );

    Widget cabeceraLogro(Competencia x) => Material(
      color: Color.lerp(d.tonos[x.id], Colors.white, .74),
      child: InkWell(
        onTap: () => w.onCompetencia(x),
        child: SizedBox(
          width: logroW,
          height: cabH,
          child: Padding(
            padding: EdgeInsets.fromLTRB(6, 6, 6, ancho ? 12 : 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                KipuIcon(
                  KipuIcono.diana,
                  size: ancho ? 20 : 15,
                  color: Color.lerp(d.tonos[x.id], Colors.black, .25)!,
                ),
                const SizedBox(height: 3),
                Text(
                  ancho ? 'Nivel de logro' : 'Logro',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: ancho ? 13.5 : 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color.lerp(d.tonos[x.id], Colors.black, .35),
                  ),
                ),
                if (ancho)
                  Text(
                    escalaCorta(d.escala),
                    style: const TextStyle(
                      fontSize: 11,
                      color: KipuColores.gris,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    /// Resumen: cuántos estudiantes hay en cada nivel.
    Widget cabeceraNiveles(Competencia x) => Material(
      color: Color.lerp(d.tonos[x.id], Colors.white, .74),
      child: InkWell(
        onTap: () => w.onCompetencia(x),
        child: SizedBox(
          width: logroW,
          height: cabH,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: ancho ? 10 : 5),
            child: _Reparto(
              conteo: contarNiveles([
                for (final e in w.todos) d.logro(x.id, e),
              ], d.escala),
              total: w.todos.length,
              escala: d.escala,
              detalle: ancho,
            ),
          ),
        ),
      ),
    );

    /// Año: un encabezado por periodo; el actual va resaltado.
    Widget cabeceraAnio(Competencia x) => Row(
      children: [
        for (final (i, p) in w.periodos.indexed)
          Tooltip(
            message: 'Ir al ${p.nombre}',
            child: Material(
              color: Color.lerp(
                d.tonos[x.id],
                Colors.white,
                i + 1 == w.periodo ? .6 : .82,
              ),
              child: InkWell(
                onTap: () => w.onPeriodo(i + 1),
                child: SizedBox(
                  width: logroW / w.periodos.length,
                  height: cabH,
                  child: Center(
                    child: Text(
                      _romanos[i % _romanos.length],
                      style: TextStyle(
                        fontSize: ancho ? 15 : 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color.lerp(d.tonos[x.id], Colors.black, .35),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    Widget celdasAnio(Competencia x, Estudiante e) => Row(
      children: [
        for (final (i, p) in w.periodos.indexed)
          Tooltip(
            message: '${d.codigos[x.id]} · ${p.nombre}',
            child: Material(
              color: Color.lerp(
                d.tonos[x.id],
                Colors.white,
                i + 1 == w.periodo ? .88 : .96,
              ),
              child: InkWell(
                onTap: () =>
                    i + 1 == w.periodo ? w.onLogro(e, x) : w.onPeriodo(i + 1),
                child: Container(
                  width: logroW / w.periodos.length,
                  height: double.infinity,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: _linea)),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: VistaNota(
                      w.logrosAnio[i + 1]?[x.id]?[e.id],
                      d.escala,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    Widget celda(RegistroColumna col, Estudiante e) {
      final (valor, recuperada) = w.notaDe(col, e);
      return _Celda(
        valor: valor,
        recuperada: recuperada,
        comentario: w.comentarios[col.id]?[e.id],
        letra: w.letraDe(col, valor),
        escala: w.escalaDe(col),
        calculada: col.tipo == 'calculada',
        automatica: esAutomatica(col.tipo),
        colores: c,
        ancho: notaW,
        onTap: () => w.onCelda(e, col),
      );
    }

    Widget pieNota(RegistroColumna col) => _CeldaMedia(
      texto: mediaColumna([
        for (final e in w.todos) ?w.notaDe(col, e).$1,
      ], w.escalaDe(col)),
      escala: w.escalaDe(col),
      ancho: notaW,
      alto: filaH,
      fijada: false,
    );

    Widget lista(int i, Widget Function(Estudiante) fila, Widget pie) =>
        ListView.builder(
          controller: _v[i],
          padding: const EdgeInsets.only(bottom: 90),
          itemExtent: filaH,
          itemCount: w.estudiantes.length + 1,
          itemBuilder: (_, k) =>
              k < w.estudiantes.length ? fila(w.estudiantes[k]) : pie,
        );

    const raya = BoxDecoration(
      border: Border(bottom: BorderSide(color: _linea)),
    );

    final nombres = Container(
      width: nombreW,
      color: c.nombres,
      child: Column(
        children: [
          Container(
            height: altoCab,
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
              (e) => _CeldaNombre(
                estudiante: e,
                numero: numeroDe[e.id] ?? 0,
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
                  ancho ? 'Media · niveles puestos' : 'Puestos',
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

    final anchoNotas =
        comps.fold(0.0, (s, x) => s + anchoGrupo(x)) + (verOtras ? otrasW : 0);

    final cuerpo = Scrollbar(
      controller: _h,
      thumbVisibility: ancho,
      child: SingleChildScrollView(
        controller: _h,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: anchoNotas,
          child: Column(
            children: [
              Row(
                children: [
                  for (final x in comps)
                    banda(
                      ancho || !resumen
                          ? '${d.codigos[x.id]} · ${x.corto}'
                          : d.codigos[x.id]!,
                      d.tonos[x.id]!,
                      anchoGrupo(x),
                      ayuda: x.nombre,
                    ),
                  if (verOtras)
                    banda(
                      'Otras columnas',
                      _tonoOtras,
                      otrasW,
                      ayuda:
                          'No son evidencia de una competencia. Edita la '
                          'columna para elegirle una.',
                    ),
                ],
              ),
              if (conCap)
                Row(
                  children: [
                    for (final x in comps) ...[
                      for (final (cap, l) in capsDe(x))
                        capacidad(
                          cap.isEmpty ? 'Varias capacidades' : cap,
                          d.tonos[x.id]!,
                          l.length * notaW,
                        ),
                      Container(
                        width: anchoMas(x) + logroW + anchoConcl(x),
                        height: capH,
                        color: Color.lerp(d.tonos[x.id], Colors.white, .8),
                      ),
                    ],
                    if (verOtras)
                      Container(
                        width: otrasW,
                        height: capH,
                        color: Color.lerp(_tonoOtras, Colors.white, .8),
                      ),
                  ],
                ),
              SizedBox(
                height: cabH,
                child: Row(
                  children: [
                    for (final x in comps) ...[
                      for (final col in colsDe(x))
                        cabeceraNota(
                          col,
                          d.tonos[x.id]!,
                          // Se mueve entre las de su misma capacidad.
                          capsDe(x).firstWhere((g) => g.$2.contains(col)).$2,
                        ),
                      if (!resumen)
                        Container(
                          width: anchoMas(x),
                          color: tonosDe(d.tonos[x.id]!).cabecera,
                          alignment: Alignment.center,
                          child: Tooltip(
                            message: 'Nueva evidencia de ${d.codigos[x.id]}',
                            child: Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => w.onNueva(x.id),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      KipuIcon(
                                        KipuIcono.agregar,
                                        size: 20,
                                        color: d.tonos[x.id]!,
                                      ),
                                      if (anchoMas(x) >= 116) ...[
                                        const SizedBox(width: 5),
                                        Text(
                                          'Evidencia',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: d.tonos[x.id],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (anio)
                        cabeceraAnio(x)
                      else if (resumen)
                        cabeceraNiveles(x)
                      else ...[
                        cabeceraLogro(x),
                        if (anchoConcl(x) > 0)
                          Container(
                            width: anchoConcl(x),
                            color: tonosDe(d.tonos[x.id]!).cabecera,
                            alignment: Alignment.bottomLeft,
                            padding: const EdgeInsets.fromLTRB(12, 0, 4, 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Conclusión descriptiva',
                                    maxLines: 2,
                                    style: TextStyle(
                                      fontSize: ancho ? 13.5 : 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color.lerp(
                                        d.tonos[x.id],
                                        Colors.black,
                                        .35,
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Llenar para todo el salón',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => w.onSalon(x),
                                  icon: KipuIcon(
                                    KipuIcono.diario,
                                    size: 18,
                                    color: Color.lerp(
                                      d.tonos[x.id],
                                      Colors.black,
                                      .35,
                                    )!,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Quitar la columna de conclusión',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: _quitarConclusion,
                                  icon: KipuIcon(
                                    KipuIcono.cerrar,
                                    size: 16,
                                    color: Color.lerp(
                                      d.tonos[x.id],
                                      Colors.black,
                                      .35,
                                    )!,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                    if (verOtras) ...[
                      for (final col in w.otras)
                        cabeceraNota(col, _tonoOtras, w.otras),
                      Container(
                        width: otrasW - w.otras.length * notaW,
                        color: tonosDe(_tonoOtras).cabecera,
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: lista(
                  1,
                  (e) => Row(
                    children: [
                      for (final x in comps) ...[
                        for (final col in colsDe(x)) celda(col, e),
                        if (!resumen)
                          Container(width: anchoMas(x), decoration: raya),
                        if (anio)
                          celdasAnio(x, e)
                        else ...[
                          _CeldaLogro(
                            valor: d.logro(x.id, e),
                            sugerido: d.sugerir(x.id, e).valor,
                            // Con la columna de al lado, el aviso sobra.
                            conclusion: anchoConcl(x) > 0
                                ? ''
                                : d.conclusion(x.id, e),
                            falta: anchoConcl(x) == 0 && d.falta(x.id, e),
                            escala: d.escala,
                            tono: d.tonos[x.id]!,
                            ancho: logroW,
                            onTap: () => w.onLogro(e, x),
                          ),
                          if (anchoConcl(x) > 0)
                            _CeldaConclusion(
                              texto: d.conclusion(x.id, e),
                              falta: d.falta(x.id, e),
                              ancho: anchoConcl(x),
                              onTap: () => w.onLogro(e, x),
                            ),
                        ],
                      ],
                      if (verOtras) ...[
                        for (final col in w.otras) celda(col, e),
                        Container(
                          width: otrasW - w.otras.length * notaW,
                          decoration: raya,
                        ),
                      ],
                    ],
                  ),
                  ColoredBox(
                    color: c.cabecera,
                    child: Row(
                      children: [
                        for (final x in comps) ...[
                          for (final col in colsDe(x)) pieNota(col),
                          if (!resumen) SizedBox(width: anchoMas(x)),
                          SizedBox(
                            width: logroW,
                            child: Text(
                              '${w.todos.where((e) => d.logro(x.id, e) != null).length}'
                              ' de ${w.todos.length}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(width: anchoConcl(x)),
                        ],
                        if (verOtras)
                          for (final col in w.otras) pieNota(col),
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
                      height: altoCab,
                      child: ColoredBox(color: c.cabecera),
                    ),
                    Positioned.fill(child: cuerpo),
                    if (w.estudiantes.isEmpty)
                      Positioned.fill(
                        top: altoCab + filaH,
                        child: _AvisoTabla(
                          icono: KipuIcono.buscar,
                          texto: 'Ningún estudiante con ese nombre',
                          accion: 'Limpiar búsqueda',
                          color: c.calculadas,
                          onTap: w.onLimpiar,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _romanos = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII'];

/// Barra con los estudiantes que hay en cada nivel de logro.
class _Reparto extends StatelessWidget {
  final List<int> conteo;
  final int total;
  final Escala escala;
  final bool detalle;
  const _Reparto({
    required this.conteo,
    required this.total,
    required this.escala,
    required this.detalle,
  });

  @override
  Widget build(BuildContext context) {
    final puestos = conteo.fold(0, (a, b) => a + b);
    final niveles = escala.valores.indexed;
    return Tooltip(
      message: [
        for (final (i, v) in niveles) '${v.codigo}: ${conteo[i]}',
        if (total > puestos) 'Sin nivel: ${total - puestos}',
      ].join('\n'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            detalle ? '$puestos de $total con nivel' : '$puestos de $total',
            maxLines: 1,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, color: KipuColores.tinta),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: Container(
              height: 9,
              color: Colors.white,
              child: Row(
                children: [
                  for (final (i, v) in niveles)
                    if (conteo[i] > 0)
                      Expanded(
                        flex: conteo[i],
                        child: ColoredBox(
                          color: Color(v.color),
                          child: const SizedBox.expand(),
                        ),
                      ),
                  if (total > puestos) Spacer(flex: total - puestos),
                ],
              ),
            ),
          ),
          if (detalle) ...[
            const SizedBox(height: 7),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  for (final (i, v) in niveles) ...[
                    if (i > 0) const SizedBox(width: 9),
                    Text(
                      '${v.codigo} ',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color.lerp(Color(v.color), Colors.black, .15),
                      ),
                    ),
                    Text(
                      '${conteo[i]}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Nivel de logro: el puesto por el docente o, en punteado, el que Kipu
/// sugiere. Debajo se ve si tiene conclusión descriptiva o si le falta.
class _CeldaLogro extends StatelessWidget {
  final String? valor;
  final String? sugerido;
  final String conclusion;
  final bool falta;
  final Escala escala;
  final Color tono;
  final double ancho;
  final VoidCallback onTap;

  const _CeldaLogro({
    required this.valor,
    required this.sugerido,
    required this.conclusion,
    required this.falta,
    required this.escala,
    required this.tono,
    required this.ancho,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sinPoner = valor == null && sugerido != null;
    return Material(
      color: Color.lerp(tono, Colors.white, .93),
      child: InkWell(
        onTap: onTap,
        child: Tooltip(
          message: sinPoner
              ? 'Kipu sugiere ${mostrarNumero(sugerido!)}. Toca para confirmar'
              : falta
              ? 'Falta la conclusión descriptiva'
              : conclusion,
          child: Container(
            width: ancho,
            height: double.infinity,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _linea)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (sinPoner)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: Color.lerp(tono, Colors.white, .55)!,
                        width: 1.3,
                      ),
                    ),
                    child: Text(
                      '¿${mostrarNumero(sugerido!)}?',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color.lerp(tono, KipuColores.gris, .4),
                      ),
                    ),
                  )
                else
                  VistaNota(valor, escala),
                if (falta || conclusion.isNotEmpty) ...[
                  const SizedBox(width: 5),
                  KipuIcon(
                    falta ? KipuIcono.aviso : KipuIcono.apuntes,
                    size: 16,
                    color: falta ? _rojo : KipuColores.gris,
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

/// Conclusión descriptiva del estudiante, al final de sus notas.
class _CeldaConclusion extends StatelessWidget {
  final String texto;
  final bool falta;
  final double ancho;
  final VoidCallback onTap;
  const _CeldaConclusion({
    required this.texto,
    required this.falta,
    required this.ancho,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = falta ? _rojo : KipuColores.gris;
    return Tooltip(
      message: texto.isEmpty
          ? (falta
                ? 'Falta la conclusión descriptiva'
                : 'Escribir una conclusión')
          : texto,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: ancho,
          height: double.infinity,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: _linea)),
          ),
          child: texto.isNotEmpty
              ? Text(
                  texto,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, height: 1.25),
                )
              : Row(
                  children: [
                    KipuIcon(
                      falta ? KipuIcono.aviso : KipuIcono.agregar,
                      size: 15,
                      color: falta ? c : c.withValues(alpha: .6),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        falta ? 'Falta escribirla' : 'Agregar',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: falta ? FontWeight.w600 : FontWeight.w400,
                          color: falta ? c : c.withValues(alpha: .8),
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

/// Botón «+ …» al final de las pestañas.
class _BotonSumar extends StatelessWidget {
  final String texto;
  final Color color;
  final String ayuda;
  final VoidCallback onTap;
  const _BotonSumar(this.texto, this.color, this.ayuda, this.onTap);

  @override
  Widget build(BuildContext context) => Tooltip(
    message: ayuda,
    child: Material(
      color: Color.lerp(color, Colors.white, .88),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              KipuIcon(KipuIcono.agregar, size: 18, color: color),
              const SizedBox(width: 6),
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
    ),
  );
}

/// Modelos de conclusión para el nivel del estudiante: los del docente y los
/// cuatro de Kipu. Devuelve el que se toca, para cambiarlo antes de guardar.
class _ModelosConclusion extends StatefulWidget {
  final Competencia comp;
  final String codigo;

  /// Las del curso, para armar la plantilla de Excel.
  final List<Competencia> comps;
  final Escala escala;
  final String logro;
  final String nivelEducativo;
  final Estudiante estudiante;

  /// Lo que ya está escrito; se puede guardar como modelo.
  final String escrito;
  const _ModelosConclusion({
    required this.comp,
    required this.codigo,
    required this.comps,
    required this.escala,
    required this.logro,
    required this.nivelEducativo,
    required this.estudiante,
    required this.escrito,
  });

  @override
  State<_ModelosConclusion> createState() => _ModelosConclusionState();
}

class _ModelosConclusionState extends State<_ModelosConclusion> {
  late final int _nivel = max(0, indiceNivel(widget.logro, widget.escala));
  List<ModeloPropio> _propios = const [];

  /// Resultado de la última subida y los modelos que había antes.
  String? _aviso;
  List<ModeloPropio>? _antes;

  @override
  void initState() {
    super.initState();
    db.leerModelosPropios().then((l) {
      if (mounted) setState(() => _propios = l);
    });
  }

  Future<void> _guardar(
    List<ModeloPropio> l, {
    String? aviso,
    List<ModeloPropio>? antes,
  }) async {
    await db.guardarModelosPropios(l);
    if (!mounted) return;
    setState(() {
      _propios = l;
      _aviso = aviso;
      _antes = antes;
    });
  }

  Future<void> _subir() async {
    final f = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );
    if (f == null) return;
    final LecturaModelos r;
    try {
      r = leerConclusiones(await f.xFile.readAsBytes());
    } catch (_) {
      if (mounted) {
        setState(() {
          _aviso = 'No se pudo leer el archivo. Usa la plantilla de Excel.';
          _antes = null;
        });
      }
      return;
    }
    final nuevos = [
      for (final m in r.modelos)
        if (!_propios.contains(m)) m,
    ];
    final n = nuevos.length;
    final partes = [
      n == 0
          ? 'No hay descripciones nuevas en el archivo.'
          : n == 1
          ? 'Se agregó 1 descripción.'
          : 'Se agregaron $n descripciones.',
      if (r.sinNivel > 0) 'Sin nivel AD, A, B o C: ${r.sinNivel}.',
      if (r.sinCompetencia > 0)
        'Con una competencia que no reconozco: ${r.sinCompetencia}.',
      if (r.largos > 0) 'Con más de $maxConclusion caracteres: ${r.largos}.',
    ];
    await _guardar(
      [...nuevos, ..._propios],
      aviso: partes.join(' '),
      antes: n == 0 ? null : _propios,
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final color = Color(w.escala.valores[_nivel].color);
    final kipu = modelosConclusion(
      comp: w.comp,
      nivelEducativo: w.nivelEducativo,
      escala: w.escala,
      logro: w.logro,
      estudiante: w.estudiante,
    );
    final mios = [
      for (final m in _propios)
        if (m.nivel == _nivel &&
            (m.competencia.isEmpty || m.competencia == w.comp.id))
          m,
    ];
    final escrito = w.escrito.trim();
    final guardable =
        escrito.isNotEmpty &&
        !kipu.contains(escrito) &&
        !mios.any((m) => m.para(w.estudiante) == escrito);

    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Text(
        t,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: KipuColores.gris,
        ),
      ),
    );

    Widget tarjeta(String t, {VoidCallback? borrar}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Color.lerp(color, Colors.white, .91),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.pop(context, t),
          child: Padding(
            padding: EdgeInsets.fromLTRB(14, 14, borrar == null ? 14 : 4, 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t,
                    style: const TextStyle(fontSize: 14, height: 1.4),
                  ),
                ),
                if (borrar != null)
                  IconButton(
                    tooltip: 'Borrar este modelo',
                    onPressed: borrar,
                    icon: const KipuIcon(
                      KipuIcono.borrar,
                      size: 18,
                      color: ColorAccion.borrar,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    return DialogoKipu(
      icono: KipuIcono.diario,
      color: color,
      ancho: 520,
      titulo: 'Modelos para ${mostrarNumero(w.logro)}',
      subtitulo: '${w.codigo} · ${w.comp.corto}',
      contenido: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            escrito.isEmpty
                ? 'Toca uno para usarlo. Después lo cambias como quieras.'
                : 'Toca uno para usarlo. Reemplaza lo que ya escribiste.',
            style: const TextStyle(fontSize: 13, color: KipuColores.gris),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _BotonSuave(
                KipuIcono.columna,
                'Subir Excel',
                ColorAccion.excel,
                _subir,
              ),
              _BotonSuave(
                KipuIcono.descargar,
                'Bajar plantilla',
                ColorAccion.mover,
                () => descargarArchivo(
                  context,
                  nombre: 'plantilla-descripciones',
                  tipo: TipoArchivo.excel,
                  que: 'Plantilla',
                  crear: () async => plantillaConclusiones(w.comps),
                ),
              ),
              if (guardable)
                _BotonSuave(
                  KipuIcono.estrella,
                  'Guardar lo que escribí',
                  ColorAccion.subir,
                  () => _guardar(
                    [
                      ModeloPropio(
                        _nivel,
                        w.comp.id,
                        quitarNombre(escrito, w.estudiante),
                      ),
                      ..._propios,
                    ],
                    aviso: 'Guardado en «Mis modelos».',
                    antes: _propios,
                  ),
                ),
            ],
          ),
          if (_aviso != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(_aviso!, style: const TextStyle(fontSize: 13)),
                  ),
                  if (_antes case final antes?)
                    TextButton(
                      onPressed: () => _guardar(antes),
                      child: const Text('Deshacer'),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          if (mios.isNotEmpty) ...[
            titulo('Mis modelos'),
            for (final m in mios)
              tarjeta(
                m.para(w.estudiante),
                borrar: () => _guardar(
                  [
                    for (final x in _propios)
                      if (x != m) x,
                  ],
                  aviso: 'Modelo borrado.',
                  antes: _propios,
                ),
              ),
          ],
          titulo('Modelos de Kipu'),
          for (final t in kipu) tarjeta(t),
        ],
      ),
    );
  }
}

// ───────────────────── Poner el nivel de logro ─────────────────────

class _PonerLogro extends StatefulWidget {
  final int cursoId;
  final String nivel;
  final int periodo;
  final String nombrePeriodo;
  final _DatosCneb datos;
  final Competencia comp;
  final List<Estudiante> estudiantes;
  final int inicio;
  final String? Function(RegistroColumna, Estudiante) notaDe;
  final Escala? Function(RegistroColumna) escalaDe;
  final Map<int, ConfigColumna> configs;

  const _PonerLogro({
    required this.cursoId,
    required this.nivel,
    required this.periodo,
    required this.nombrePeriodo,
    required this.datos,
    required this.comp,
    required this.estudiantes,
    required this.inicio,
    required this.notaDe,
    required this.escalaDe,
    required this.configs,
  });

  @override
  State<_PonerLogro> createState() => _PonerLogroState();
}

class _PonerLogroState extends State<_PonerLogro> {
  late int _i = max(0, widget.inicio);
  late final _logros = {...?widget.datos.logros[widget.comp.id]};
  late final _textos = {...?widget.datos.conclusiones[widget.comp.id]};
  late final _campo = TextEditingController(text: _textos[_e.id]);

  Estudiante get _e => widget.estudiantes[_i];

  @override
  void dispose() {
    // Al cerrar con la ✕ o tocando afuera, lo escrito no se pierde.
    _guardarTexto();
    _campo.dispose();
    super.dispose();
  }

  void _guardarTexto() {
    final t = _campo.text.trim();
    if (t == (_textos[_e.id] ?? '')) return;
    _textos[_e.id] = t;
    db.guardarConclusion(
      widget.cursoId,
      widget.periodo,
      widget.comp.id,
      _e.id,
      t,
    );
    if (t.isNotEmpty) _mostrarColumna();
  }

  /// Al escribir la primera conclusión, su columna aparece en la tabla.
  Future<void> _mostrarColumna() async {
    final m = await db.leerModeloRegistro(widget.cursoId);
    if (m.conclusiones) return;
    await db.guardarModeloRegistro(
      widget.cursoId,
      m.copiar(conclusiones: true),
    );
  }

  Future<void> _elegirModelo() async {
    final d = widget.datos;
    final t = await showDialog<String>(
      context: context,
      builder: (_) => _ModelosConclusion(
        comp: widget.comp,
        codigo: d.codigos[widget.comp.id]!,
        comps: d.modelo.lista,
        escala: d.escala,
        logro: _logros[_e.id]!,
        nivelEducativo: widget.nivel,
        estudiante: _e,
        escrito: _campo.text,
      ),
    );
    if (t == null || !mounted) return;
    // Con un nombre largo el modelo puede pasarse un poco.
    setState(
      () => _campo.text = t.length > maxConclusion
          ? t.substring(0, maxConclusion)
          : t,
    );
  }

  void _poner(String? v) {
    setState(() {
      if (v == null) {
        _logros.remove(_e.id);
      } else {
        _logros[_e.id] = v;
      }
    });
    db.ponerLogros(widget.periodo, widget.comp.id, {_e.id: v});
  }

  void _ir(int i) {
    _guardarTexto();
    if (i < 0 || i >= widget.estudiantes.length) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _i = i;
      _campo.text = _textos[_e.id] ?? '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, d = w.datos;
    final tono = d.tonos[w.comp.id]!;
    final escala = d.escala;
    final valor = _logros[_e.id];
    final sug = d.sugerir(w.comp.id, _e);
    final cols = d.columnas[w.comp.id] ?? const <RegistroColumna>[];
    final pide = d.modelo.conclusiones && enInicio(valor, escala);

    Widget etiqueta(String t, [Widget? cola]) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              t,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: KipuColores.gris,
              ),
            ),
          ),
          ?cola,
        ],
      ),
    );

    final evidencias = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in cols)
          Tooltip(
            message: [
              c.tema ?? c.codigo,
              if (w.configs[c.id] case final x?) ...[
                if (x.capacidad.isNotEmpty) x.capacidad,
                if (x.criterio.isNotEmpty) 'Criterio: ${x.criterio}',
              ],
            ].join('\n'),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
              constraints: const BoxConstraints(minHeight: 41),
              decoration: BoxDecoration(
                color: KipuColores.fondo,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.codigo,
                    style: const TextStyle(
                      fontSize: 13,
                      color: KipuColores.gris,
                    ),
                  ),
                  const SizedBox(width: 7),
                  VistaNota(w.notaDe(c, _e), w.escalaDe(c)),
                ],
              ),
            ),
          ),
      ],
    );

    final Widget niveles;
    if (escala.numerica) {
      niveles = Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (
            var n = (escala.maximo ?? 20).round();
            n >= (escala.minimo ?? 0).round();
            n--
          )
            _NumeroLogro(
              n: n,
              escala: escala,
              elegido: double.tryParse(valor ?? '') == n,
              onTap: () => _poner('$n'),
            ),
        ],
      );
    } else {
      niveles = LayoutBuilder(
        builder: (context, caja) {
          final porFila = caja.maxWidth >= 440 ? escala.valores.length : 2;
          final an = (caja.maxWidth - 10 * (porFila - 1)) / porFila;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (i, v) in escala.valores.indexed)
                SizedBox(
                  width: an,
                  height: MediaQuery.textScalerOf(context).scale(102),
                  child: _BotonValor(
                    valor: v,
                    primero: i == 0,
                    elegido: v.codigo == valor,
                    atajo: i + 1,
                    onTap: () => _poner(v.codigo),
                  ),
                ),
            ],
          );
        },
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabezaHoja(
          avatar: AvatarEstudiante(_e, tam: 44),
          color: tono,
          titulo: '${tituloNombre(_e.apellidos)}, ${tituloNombre(_e.nombres)}',
          subtitulo:
              '${_i + 1} de ${w.estudiantes.length} · ${w.nombrePeriodo}',
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: Color.lerp(tono, Colors.white, .9),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: tono,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  d.codigos[w.comp.id]!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  w.comp.nombre,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        etiqueta('Evidencias del periodo'),
        if (cols.isEmpty)
          const Text(
            'Aún no hay evidencias de esta competencia.',
            style: TextStyle(fontSize: 13.5, color: KipuColores.gris),
          )
        else
          evidencias,
        etiqueta(
          'Nivel de logro',
          valor == null
              ? null
              : InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _poner(null),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      'Quitar',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _rojo,
                      ),
                    ),
                  ),
                ),
        ),
        if (sug.valor != null && valor != sug.valor)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Kipu sugiere ${mostrarNumero(sug.valor!)}. ${sug.resumen}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: KipuColores.gris,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _BotonSuave(
                  KipuIcono.check,
                  'Usar',
                  tono,
                  () => _poner(sug.valor),
                ),
              ],
            ),
          ),
        niveles,
        etiqueta(
          pide
              ? 'Conclusión descriptiva · necesaria en este nivel'
              : 'Conclusión descriptiva (opcional)',
          valor == null
              ? null
              : _BotonSuave(
                  KipuIcono.diario,
                  'Usar un modelo',
                  tono,
                  _elegirModelo,
                ),
        ),
        TextField(
          key: const Key('conclusion'),
          controller: _campo,
          minLines: 3,
          maxLines: 5,
          maxLength: maxConclusion,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: valor == null
                ? 'Pon primero el nivel de logro y podrás usar un modelo'
                : 'Qué logró, qué le falta y cómo puede mejorar en esta '
                      'competencia',
            hintMaxLines: 2,
            enabledBorder: pide && _campo.text.trim().isEmpty
                ? OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: _rojo),
                  )
                : null,
          ),
        ),
        // La key cambia con el estudiante: el dictado de uno no pasa al otro.
        Dictado(
          key: ValueKey(('dictado', _e.id)),
          campo: _campo,
          color: tono,
          maximo: maxConclusion,
          alCambiar: () => setState(() {}),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            if (_i > 0) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _ir(_i - 1),
                  child: const Text('Anterior'),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: tono),
                onPressed: () => _ir(_i + 1),
                child: Text(
                  _i < w.estudiantes.length - 1 ? 'Siguiente' : 'Listo',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NumeroLogro extends StatelessWidget {
  final int n;
  final Escala escala;
  final bool elegido;
  final VoidCallback onTap;
  const _NumeroLogro({
    required this.n,
    required this.escala,
    required this.elegido,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tramo = escala.valores
        .where((v) => v.desde != null && n >= v.desde!)
        .firstOrNull;
    final c = tramo == null ? KipuColores.gris : Color(tramo.color);
    return Tooltip(
      message: tramo?.descripcion ?? '$n',
      child: Material(
        color: elegido ? c : Color.lerp(c, Colors.white, .88),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 42,
            child: Center(
              child: Text(
                '$n',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: elegido ? Colors.white : c,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opciones de una competencia: usar las sugerencias que faltan.
Future<void> _menuCompetencia(
  BuildContext context, {
  required _DatosCneb datos,
  required Competencia comp,
  required int periodo,
  required List<Estudiante> estudiantes,
  required VoidCallback onEvidencia,
  required VoidCallback onSalon,
  required VoidCallback onRefuerzo,
  VoidCallback? onOcultar,
}) async {
  final tono = datos.tonos[comp.id]!;
  final vacios = {
    for (final e in estudiantes)
      if (datos.logro(comp.id, e) == null)
        if (datos.sugerir(comp.id, e).valor case final v?) e.id: v,
  };
  final puestos = estudiantes
      .where((e) => datos.logro(comp.id, e) != null)
      .length;
  final n = vacios.length;
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) {
      Widget opcion(KipuIcono i, Color c, String t, String detalle, String v) =>
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: Cuadrito(i, c, tam: 38),
            title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(detalle),
            onTap: () => Navigator.pop(ctx, v),
          );
      return DialogoKipu(
        icono: KipuIcono.diana,
        color: tono,
        titulo: '${datos.codigos[comp.id]} · Nivel de logro',
        subtitulo: '$puestos de ${estudiantes.length} estudiantes con nivel',
        contenido: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(comp.nombre),
            ),
            if (n > 0)
              opcion(
                KipuIcono.check,
                ColorAccion.agregar,
                n == 1 ? 'Usar 1 sugerencia' : 'Usar las $n sugerencias',
                'Solo llena los que no tienen nivel. Después puedes cambiar '
                    'cualquiera.',
                'sugerencias',
              ),
            if (puestos > 0)
              opcion(
                KipuIcono.diario,
                const Color(0xFFD6336C),
                'Conclusiones de todo el salón',
                'Un modelo para cada estudiante según su nivel',
                'salon',
              ),
            if (puestos + n > 0)
              opcion(
                KipuIcono.diana,
                const Color(0xFFF59E0B),
                'Plan de refuerzo',
                'Grupo, meta y actividades para quienes lo necesitan',
                'refuerzo',
              ),
            opcion(
              KipuIcono.columna,
              ColorAccion.subir,
              'Nueva evidencia',
              'Una columna de notas para esta competencia',
              'evidencia',
            ),
            if (onOcultar != null)
              opcion(
                KipuIcono.cerrar,
                ColorAccion.mover,
                'Quitar de este periodo',
                'Aún no tiene notas. Vuelve con «+ Competencia».',
                'ocultar',
              ),
          ],
        ),
      );
    },
  );
  if (r == 'evidencia') onEvidencia();
  if (r == 'salon') onSalon();
  if (r == 'refuerzo') onRefuerzo();
  if (r == 'ocultar') onOcultar?.call();
  if (r == 'sugerencias') {
    await db.ponerLogros(periodo, comp.id, vacios);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            n == 1
                ? 'Se puso 1 nivel de logro.'
                : 'Se pusieron $n niveles de logro.',
          ),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => db.ponerLogros(periodo, comp.id, {
              for (final e in vacios.keys) e: null,
            }),
          ),
        ),
      );
  }
}

// ───────────────────── Conclusiones de todo el salón ─────────────────────

Future<void> _conclusionesDelSalon(
  BuildContext context, {
  required int cursoId,
  required String nivel,
  required int periodo,
  required String nombrePeriodo,
  required _DatosCneb datos,
  required Competencia comp,
  required List<Estudiante> estudiantes,
}) async {
  final avisos = ScaffoldMessenger.of(context);
  void avisar(String t, [VoidCallback? deshacer]) => avisos
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        persist: false,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 88),
        content: Text(t),
        action: deshacer == null
            ? null
            : SnackBarAction(label: 'Deshacer', onPressed: deshacer),
      ),
    );
  final conNivel = [
    for (final e in estudiantes)
      if (indiceNivel(datos.logro(comp.id, e), datos.escala) >= 0) e,
  ];
  final faltan = [
    for (final e in conNivel)
      if (datos.conclusion(comp.id, e).isEmpty) e,
  ];
  if (faltan.isEmpty) {
    avisar(
      conNivel.isEmpty
          ? 'Pon primero el nivel de logro de tus estudiantes.'
          : 'Todos los que tienen nivel ya tienen su conclusión.',
    );
    return;
  }
  final propios = await db.leerModelosPropios();
  if (!context.mounted) return;
  final textos = await _hoja<Map<int, String>>(
    context,
    _ConclusionesSalon(
      nivel: nivel,
      nombrePeriodo: nombrePeriodo,
      datos: datos,
      comp: comp,
      estudiantes: faltan,
      yaTienen: conNivel.length - faltan.length,
      propios: propios,
    ),
    ancho: 620,
  );
  if (textos == null || textos.isEmpty) return;
  await db.guardarConclusiones(cursoId, periodo, comp.id, textos);
  // La columna aparece para ver lo que se guardó.
  final m = await db.leerModeloRegistro(cursoId);
  if (!m.conclusiones) {
    await db.guardarModeloRegistro(cursoId, m.copiar(conclusiones: true));
  }
  final n = textos.length;
  avisar(
    n == 1 ? 'Se guardó 1 conclusión.' : 'Se guardaron $n conclusiones.',
    () => db.guardarConclusiones(cursoId, periodo, comp.id, {
      for (final id in textos.keys) id: '',
    }),
  );
}

/// Un borrador por estudiante, tomado de los modelos de su nivel. El docente
/// revisa, cambia o quita, y se guardan juntos.
class _ConclusionesSalon extends StatefulWidget {
  final String nivel;
  final String nombrePeriodo;
  final _DatosCneb datos;
  final Competencia comp;
  final List<Estudiante> estudiantes;
  final int yaTienen;
  final List<ModeloPropio> propios;
  const _ConclusionesSalon({
    required this.nivel,
    required this.nombrePeriodo,
    required this.datos,
    required this.comp,
    required this.estudiantes,
    required this.yaTienen,
    required this.propios,
  });

  @override
  State<_ConclusionesSalon> createState() => _ConclusionesSalonState();
}

class _ConclusionesSalonState extends State<_ConclusionesSalon> {
  final _campos = <int, TextEditingController>{};
  final _modelos = <int, List<String>>{};
  final _cual = <int, int>{};
  final _fuera = <int>{};
  late final Set<int> _niveles;

  int _nivelDe(Estudiante e) =>
      indiceNivel(widget.datos.logro(widget.comp.id, e), widget.datos.escala);

  @override
  void initState() {
    super.initState();
    final w = widget;
    // Se van turnando los modelos para que el salón no quede con el mismo.
    final turno = <int, int>{};
    for (final e in w.estudiantes) {
      final n = _nivelDe(e);
      final l = _modelos[e.id] = [
        for (final m in w.propios)
          if (m.nivel == n &&
              (m.competencia.isEmpty || m.competencia == w.comp.id))
            m.para(e),
        ...modelosConclusion(
          comp: w.comp,
          nivelEducativo: w.nivel,
          escala: w.datos.escala,
          logro: w.datos.logro(w.comp.id, e),
          estudiante: e,
        ),
      ];
      final i = turno[n] ?? 0;
      turno[n] = i + 1;
      _cual[e.id] = l.isEmpty ? 0 : i % l.length;
      _campos[e.id] = TextEditingController(text: _texto(e.id));
    }
    _niveles = {for (final e in w.estudiantes) _nivelDe(e)};
  }

  String _texto(int id) {
    final l = _modelos[id]!;
    if (l.isEmpty) return '';
    final t = l[_cual[id]!];
    return t.length > maxConclusion ? t.substring(0, maxConclusion) : t;
  }

  @override
  void dispose() {
    for (final c in _campos.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _otro(int id) {
    final l = _modelos[id]!;
    if (l.isEmpty) return;
    setState(() {
      _cual[id] = (_cual[id]! + 1) % l.length;
      _campos[id]!.text = _texto(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, d = w.datos;
    final tono = d.tonos[w.comp.id]!;
    final ver = [
      for (final e in w.estudiantes)
        if (_niveles.contains(_nivelDe(e)) && !_fuera.contains(e.id)) e,
    ];
    final cuantos = <int, int>{};
    for (final e in w.estudiantes) {
      if (_fuera.contains(e.id)) continue;
      cuantos.update(_nivelDe(e), (n) => n + 1, ifAbsent: () => 1);
    }

    Widget tarjeta(Estudiante e) {
      final color = Color(d.escala.valores[_nivelDe(e)].color);
      return Container(
        key: ValueKey(e.id),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 12),
        decoration: BoxDecoration(
          color: Color.lerp(color, Colors.white, .92),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  mostrarNumero(d.logro(w.comp.id, e)!),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${tituloNombre(e.apellidos)}, ${tituloNombre(e.nombres)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Dictado(
                  campo: _campos[e.id]!,
                  color: tono,
                  maximo: maxConclusion,
                  compacto: true,
                ),
                IconButton(
                  tooltip: 'Usar otro modelo',
                  onPressed: () => _otro(e.id),
                  icon: KipuIcon(KipuIcono.refrescar, size: 18, color: tono),
                ),
                IconButton(
                  tooltip: 'No ponerle conclusión',
                  onPressed: () => setState(() => _fuera.add(e.id)),
                  icon: const KipuIcon(
                    KipuIcono.cerrar,
                    size: 16,
                    color: KipuColores.gris,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: TextField(
                controller: _campos[e.id],
                minLines: 2,
                maxLines: 8,
                maxLength: maxConclusion,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 14, height: 1.35),
                decoration: const InputDecoration(
                  counterText: '',
                  contentPadding: EdgeInsets.all(12),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabezaHoja(
          icono: KipuIcono.diario,
          color: tono,
          titulo: 'Conclusiones del salón',
          subtitulo:
              '${d.codigos[w.comp.id]} · ${w.comp.corto} · ${w.nombrePeriodo}',
        ),
        const SizedBox(height: 12),
        Text(
          [
            'Cada estudiante tiene un modelo según su nivel. Revisa y cambia '
                'lo que quieras antes de guardar.',
            if (w.yaTienen == 1) 'No se toca la que ya está escrita.',
            if (w.yaTienen > 1)
              'No se tocan las ${w.yaTienen} que ya están escritas.',
          ].join(' '),
          style: const TextStyle(
            fontSize: 13.5,
            height: 1.35,
            color: KipuColores.gris,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, v) in d.escala.valores.indexed)
              if (cuantos[i] case final n?)
                FilterChip(
                  label: Text(
                    '${d.escala.numerica ? v.descripcion : v.codigo} · $n',
                  ),
                  selected: _niveles.contains(i),
                  showCheckmark: true,
                  selectedColor: Color.lerp(Color(v.color), Colors.white, .8),
                  onSelected: (si) =>
                      setState(() => si ? _niveles.add(i) : _niveles.remove(i)),
                ),
          ],
        ),
        const SizedBox(height: 12),
        for (final e in ver) tarjeta(e),
        const SizedBox(height: 4),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: tono),
          onPressed: ver.isEmpty
              ? null
              : () => Navigator.pop(context, {
                  for (final e in ver)
                    if (_campos[e.id]!.text.trim().isNotEmpty)
                      e.id: _campos[e.id]!.text.trim(),
                }),
          child: Text(
            ver.length == 1
                ? 'Guardar 1 conclusión'
                : 'Guardar ${ver.length} conclusiones',
          ),
        ),
      ],
    );
  }
}

// ───────────────────── Competencias del periodo ─────────────────────

/// Tarjeta para agregar una competencia; muestra sus capacidades.
class _TarjetaComp extends StatelessWidget {
  final Competencia comp;
  final String codigo;
  final Color tono;
  final VoidCallback onTap;
  const _TarjetaComp({
    required this.comp,
    required this.codigo,
    required this.tono,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final caps = capacidadesCneb[comp.id] ?? const <String>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Color.lerp(tono, Colors.white, .91),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tono,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    codigo,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        comp.nombre,
                        style: const TextStyle(
                          fontSize: 14.5,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (caps.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          caps.join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.3,
                            color: KipuColores.gris,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                KipuIcon(KipuIcono.agregar, size: 22, color: tono),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Periodo sin notas: se elige con qué competencia empezar.
class _EmpezarCneb extends StatelessWidget {
  final String periodo;
  final List<Competencia> competencias;
  final Map<String, String> codigos;
  final Map<String, Color> tonos;
  final ValueChanged<String> onElegir;
  const _EmpezarCneb({
    required this.periodo,
    required this.competencias,
    required this.codigos,
    required this.tonos,
    required this.onElegir,
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 90),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: Cuadrito(KipuIcono.diana, Color(0xFF0FA47F), tam: 54),
              ),
              const SizedBox(height: 12),
              const Text(
                '¿Qué competencia trabajas primero?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Toca una para abrir su registro del $periodo. Las demás las '
                'agregas cuando las necesites.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  color: KipuColores.gris,
                ),
              ),
              const SizedBox(height: 16),
              for (final c in competencias)
                _TarjetaComp(
                  comp: c,
                  codigo: codigos[c.id]!,
                  tono: tonos[c.id]!,
                  onTap: () => onElegir(c.id),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Las del área que faltan en el periodo y las transversales.
Future<String?> _agregarCompetencia(
  BuildContext context, {
  required ModeloRegistro modelo,
  required List<Competencia> visibles,
  required String nivel,
}) {
  final todas = modelo.conTransversales(nivel);
  final codigos = codigosCompetencias(todas), tonos = _coloresComp(todas);
  final faltan = [
    for (final c in todas)
      if (!visibles.any((x) => x.id == c.id)) c,
  ];
  return _hoja<String>(
    context,
    Builder(
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CabezaHoja(
            icono: KipuIcono.diana,
            color: KipuColores.morado,
            titulo: 'Agregar competencia',
            subtitulo: faltan.isEmpty
                ? 'Ya tienes todas en este periodo'
                : 'Toca la que vas a trabajar en este periodo',
          ),
          const SizedBox(height: 14),
          for (final (i, c) in faltan.indexed) ...[
            if (c.transversal && (i == 0 || !faltan[i - 1].transversal))
              const Padding(
                padding: EdgeInsets.only(top: 4, bottom: 8),
                child: Text(
                  'Transversales',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: KipuColores.gris,
                  ),
                ),
              ),
            _TarjetaComp(
              comp: c,
              codigo: codigos[c.id]!,
              tono: tonos[c.id]!,
              onTap: () => Navigator.pop(ctx, c.id),
            ),
          ],
        ],
      ),
    ),
    ancho: 560,
  );
}

// ───────────────────── Elegir el modelo de registro ─────────────────────

Future<void> _elegirModelo(
  BuildContext context,
  CursoConColegio datos,
  ColoresRegistro colores,
) async {
  final actual = await db.leerModeloRegistro(datos.curso.id);
  final anio = await db.verAnioActivo().first;
  if (!context.mounted) return;
  await _hoja<void>(
    context,
    _FormModelo(datos: datos, actual: actual, anio: anio, colores: colores),
    ancho: 560,
  );
}

class _FormModelo extends StatefulWidget {
  final CursoConColegio datos;
  final ModeloRegistro actual;
  final int anio;
  final ColoresRegistro colores;
  const _FormModelo({
    required this.datos,
    required this.actual,
    required this.anio,
    required this.colores,
  });

  @override
  State<_FormModelo> createState() => _FormModeloState();
}

class _FormModeloState extends State<_FormModelo> {
  late final _nuevo = widget.actual.competencias.isEmpty;
  late ModeloRegistro _m = _nuevo
      ? widget.actual.copiar(
          escala: escalaCnebSugerida(widget.datos.curso, widget.anio),
          competencias: competenciasDelCurso(widget.datos.curso),
        )
      : widget.actual;
  bool _todos = false;
  late final String _areaInicial = widget.actual.area.isNotEmpty
      ? widget.actual.area
      : (_m.lista
                .where((c) => !c.transversal)
                .firstOrNull
                ?.areas[widget.datos.curso.nivel] ??
            '');
  late String _area = _areaInicial;
  String? _error;

  Future<void> _guardar() async {
    if (_m.cneb && _m.competencias.isEmpty) {
      setState(
        () => _error = _area.isEmpty
            ? 'Escoge el área'
            : 'Elige al menos una competencia',
      );
      return;
    }
    final cur = widget.datos.curso;
    await db.guardarModeloRegistro(cur.id, _m);
    if (_todos) {
      // En los demás cursos, cada uno con las competencias de su área.
      for (final c in await db.verCursos().first) {
        if (c.colegio.id != widget.datos.colegio.id || c.curso.id == cur.id) {
          continue;
        }
        final suyo = await db.leerModeloRegistro(c.curso.id);
        final comps = suyo.competencias.isNotEmpty
            ? suyo.competencias
            : competenciasDelCurso(c.curso);
        if (_m.cneb && comps.isEmpty) continue;
        await db.guardarModeloRegistro(
          c.curso.id,
          suyo.copiar(
            cneb: _m.cneb,
            escala: suyo.competencias.isNotEmpty
                ? suyo.escala
                : escalaCnebSugerida(c.curso, widget.anio),
            competencias: comps,
            conclusiones: _m.cneb ? _m.conclusiones : null,
          ),
        );
      }
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.datos.curso;
    final areas = competenciasPorArea(cur.nivel)
      ..removeWhere((_, l) => l.first.transversal);
    final trans = transversales(cur.nivel);

    Widget modelo(bool cneb, String titulo, String texto, Widget dibujo) {
      final on = _m.cneb == cneb;
      final tono = cneb ? const Color(0xFF0FA47F) : const Color(0xFF2F7BFF);
      return Expanded(
        child: Material(
          color: on ? Color.lerp(tono, Colors.white, .92) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: on ? tono : const Color(0xFFE6E7F0),
              width: on ? 2 : 1.5,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() => _m = _m.copiar(cneb: cneb)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  dibujo,
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          titulo,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (on) KipuIcon(KipuIcono.check, size: 18, color: tono),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    texto,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.3,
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

    Widget etiqueta(String t) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(
        t,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: KipuColores.gris,
        ),
      ),
    );

    Widget fila(Competencia c) {
      final on = _m.competencias.contains(c.id);
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() {
          _error = null;
          _m = _m.copiar(
            competencias: on
                ? [
                    for (final x in _m.competencias)
                      if (x != c.id) x,
                  ]
                : [..._m.competencias, c.id],
          );
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: on ? const Color(0xFF0FA47F) : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: on
                        ? const Color(0xFF0FA47F)
                        : const Color(0xFFCFD0DE),
                    width: 1.5,
                  ),
                ),
                child: on
                    ? const Center(
                        child: KipuIcon(
                          KipuIcono.check,
                          size: 15,
                          color: Colors.white,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  c.nombre,
                  style: const TextStyle(fontSize: 14, height: 1.25),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabezaHoja(
          icono: KipuIcono.rubrica,
          color: ColorAccion.subir,
          titulo: 'Modelo de registro',
          subtitulo:
              '${cur.nombre} · ${_gradoCorto(cur)}. Tus notas no se borran al '
              'cambiar.',
        ),
        const SizedBox(height: 16),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              modelo(
                false,
                'Registro libre',
                'Creas las columnas que quieras y Kipu saca el promedio.',
                const _MiniModelo(cneb: false),
              ),
              const SizedBox(width: 12),
              modelo(
                true,
                'Registro CNEB',
                'Por competencias, con nivel de logro y conclusión. Para '
                    'colegio estatal.',
                const _MiniModelo(cneb: true),
              ),
            ],
          ),
        ),
        if (_m.cneb) ...[
          etiqueta('Nivel de logro en'),
          KipuSegmentos(
            const ['Letras: AD, A, B, C', 'Números: 0 a 20'],
            _m.escala == 'vigesimal' ? 1 : 0,
            (i) => setState(
              () => _m = _m.copiar(escala: i == 1 ? 'vigesimal' : 'cneb'),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'El Minedu anunció notas de 0 a 20 desde 2027, a partir de 2.° '
              'de primaria. Si cambias la escala, vuelve a poner los niveles '
              'que ya tenías.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: KipuColores.gris,
              ),
            ),
          ),
          etiqueta('Área'),
          DropdownButtonFormField<String>(
            initialValue: areas.containsKey(_area) ? _area : null,
            isExpanded: true,
            icon: KipuIcon(KipuIcono.abajo, size: 20, color: KipuColores.gris),
            decoration: const InputDecoration(hintText: 'Escoge el área'),
            items: [
              for (final a in areas.keys)
                DropdownMenuItem(
                  value: a,
                  child: Text(a, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (a) => setState(() {
              _error = null;
              _area = a!;
              _m = _m.copiar(
                area: a,
                competencias: [
                  for (final c in areas[a]!) c.id,
                  for (final c in trans)
                    if (_m.competencias.contains(c.id)) c.id,
                ],
              );
            }),
          ),
          if (widget.actual.cneb && !_nuevo && _area != _areaInicial)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Las notas del área anterior no se borran: quedan en «Otras».',
                style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
              ),
            ),
          if (areas[_area] case final lista?) ...[
            etiqueta('Competencias del área'),
            for (final c in lista) fila(c),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'En cada periodo ves solo las que trabajas. Las demás y las '
                'transversales se agregan con «+ Competencia».',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: KipuColores.gris,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _Interruptor(
            base: const Color(0xFFD6336C),
            icono: KipuIcono.editar,
            titulo: 'Columna de conclusión descriptiva',
            detalle: 'Es opcional. El SIAGIE la pide cuando el nivel es C.',
            valor: _m.conclusiones,
            onCambio: (v) => setState(() => _m = _m.copiar(conclusiones: v)),
          ),
        ],
        const SizedBox(height: 12),
        _Interruptor(
          base: const Color(0xFF0FA47F),
          icono: KipuIcono.colegio,
          titulo: 'Usar en todos mis cursos de este colegio',
          detalle: widget.datos.colegio.nombre,
          valor: _todos,
          onCambio: (v) => setState(() => _todos = v),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          AvisoError(_error!),
        ],
        const SizedBox(height: 16),
        FilledButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}

/// Dibujo pequeño de cada modelo.
class _MiniModelo extends StatelessWidget {
  final bool cneb;
  const _MiniModelo({required this.cneb});

  @override
  Widget build(BuildContext context) {
    Widget bloque(Color c, {double alto = 9, int flex = 1}) => Expanded(
      flex: flex,
      child: Container(
        height: alto,
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
    const vacio = Color(0xFFE9EAF3);
    Color claro(Color c, [double t = .75]) => Color.lerp(c, Colors.white, t)!;
    const azul = Color(0xFF2F7BFF), verde = Color(0xFF0FA47F);
    const naranja = Color(0xFFF07A1A);
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE6E7F0)),
      ),
      child: Column(
        children: [
          Row(
            children: cneb
                ? [
                    bloque(vacio, flex: 3, alto: 11),
                    bloque(azul, flex: 3, alto: 11),
                    bloque(verde, flex: 3, alto: 11),
                    bloque(naranja, flex: 3, alto: 11),
                  ]
                : [
                    bloque(vacio, flex: 3, alto: 11),
                    for (var i = 0; i < 4; i++)
                      bloque(claro(azul, .6), flex: 2, alto: 11),
                    bloque(azul, flex: 2, alto: 11),
                  ],
          ),
          for (var f = 0; f < 3; f++)
            Row(
              children: cneb
                  ? [
                      bloque(vacio, flex: 3),
                      for (final c in [azul, verde, naranja]) ...[
                        bloque(vacio),
                        bloque(vacio),
                        bloque(claro(c, .45)),
                      ],
                    ]
                  : [
                      bloque(vacio, flex: 3),
                      for (var i = 0; i < 4; i++) bloque(vacio, flex: 2),
                      bloque(claro(azul, .45), flex: 2),
                    ],
            ),
        ],
      ),
    );
  }
}

/// Capacidades de la competencia; «Varias a la vez» si las combina.
class _ElegirCapacidad extends StatelessWidget {
  final List<String> capacidades;
  final String elegida;
  final Color tono;
  final ValueChanged<String> onTap;
  const _ElegirCapacidad({
    required this.capacidades,
    required this.elegida,
    required this.tono,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final c in ['', ...capacidades])
        Material(
          color: Color.lerp(tono, Colors.white, elegida == c ? .8 : .94),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: elegida == c ? tono : Colors.transparent,
              width: 1.6,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onTap(c),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: Text(
                c.isEmpty ? 'Varias a la vez' : c,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: elegida == c ? FontWeight.w600 : FontWeight.w500,
                  color: Color.lerp(tono, Colors.black, .35),
                ),
              ),
            ),
          ),
        ),
      Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Color.lerp(tono, Colors.white, .5)!),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final v = await _escribirCapacidad(context, tono);
            if (v != null && v.isNotEmpty) onTap(v);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                KipuIcon(KipuIcono.agregar, size: 15, color: tono),
                const SizedBox(width: 5),
                Text(
                  'Escribir otra',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tono,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

/// Una capacidad que no está en la lista (otro currículo o un cambio nuevo).
Future<String?> _escribirCapacidad(BuildContext context, Color tono) {
  var texto = '';
  return showDialog<String>(
    context: context,
    builder: (ctx) => DialogoKipu(
      icono: KipuIcono.editar,
      color: tono,
      titulo: 'Otra capacidad',
      subtitulo: 'Se guarda para tus próximas notas',
      contenido: TextField(
        autofocus: true,
        maxLength: 160,
        minLines: 1,
        maxLines: 3,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (v) => texto = v.trim(),
        decoration: const InputDecoration(labelText: 'Capacidad'),
      ),
      acciones: [
        OutlinedButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, texto),
          child: const Text('Agregar'),
        ),
      ],
    ),
  );
}

/// De qué competencia es evidencia una columna.
class _ElegirCompetencia extends StatelessWidget {
  final List<Competencia> competencias;
  final String elegida;
  final ValueChanged<String> onTap;
  const _ElegirCompetencia({
    required this.competencias,
    required this.elegida,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final codigos = codigosCompetencias(competencias);
    final tonos = _coloresComp(competencias);
    Widget opcion(String id, String texto, Color c) {
      final on = elegida == id;
      return Material(
        color: on ? c : Color.lerp(c, Colors.white, .9),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onTap(id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: on ? Colors.white : c,
              ),
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in competencias)
          opcion(c.id, '${codigos[c.id]} · ${c.corto}', tonos[c.id]!),
        opcion(
          competencias.any((c) => c.id == elegida) ? '' : elegida,
          'Ninguna',
          _tonoOtras,
        ),
      ],
    );
  }
}
