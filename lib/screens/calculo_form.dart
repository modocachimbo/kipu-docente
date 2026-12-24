import 'package:flutter/material.dart';

import '../data/academico.dart';
import '../data/calculo.dart';
import '../data/cneb.dart';
import '../data/columnas.dart';
import '../data/columnas_db.dart';
import '../data/database.dart';
import '../data/paises.dart';
import '../data/registro.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';

const _linea = Color(0xFFE6E7F0);
const _rojo = Color(0xFFC2334A);
const _verde = Color(0xFF0E7A5F);

/// Configura una columna calculada: qué calcula, qué columnas entran, los
/// pesos por grupo o la fórmula, y muestra cómo quedaría con 3 estudiantes.
class EditorCalculo extends StatefulWidget {
  final int cursoId;
  final int periodo;
  final int? columnaId;
  final Calculo calculo;
  final ConfigColumna cfg;
  final Escala salida;
  final Color base;
  final ValueChanged<Calculo> onCambio;

  const EditorCalculo({
    super.key,
    required this.cursoId,
    required this.periodo,
    this.columnaId,
    required this.calculo,
    required this.cfg,
    required this.salida,
    required this.base,
    required this.onCambio,
  });

  @override
  State<EditorCalculo> createState() => _EditorCalculoState();
}

class _EditorCalculoState extends State<EditorCalculo> {
  ConfigAcademica? _config;
  List<ColumnaDato> _todas = const [];

  /// Columnas de recuperación: ya cuentan dentro de la que recuperan.
  Set<int> _recuperaciones = const {};
  List<(Estudiante, Desglose)>? _muestra;
  int _pedido = 0;

  Calculo get c => widget.calculo;
  Color get base => widget.base;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void didUpdateWidget(EditorCalculo old) {
    super.didUpdateWidget(old);
    if (old.calculo.aJson().toString() != c.aJson().toString() ||
        old.salida.id != widget.salida.id ||
        old.cfg.aTexto() != widget.cfg.aTexto()) {
      _previa();
    }
  }

  Future<void> _cargar() async {
    final anio = await db.verAnioActivo().first;
    final config = await db.verConfigAcademica(anio).first;
    final todas = await db.columnasParaCalculo(widget.cursoId, config);
    final configs = await db.verConfigsColumnas().first;
    if (!mounted) return;
    setState(() {
      _config = config;
      _todas = todas;
      _recuperaciones = {
        for (final e in configs.entries)
          if (e.value.recupera != null) e.key,
      };
    });
    _previa();
  }

  Future<void> _previa() async {
    final config = _config;
    if (config == null) return;
    final n = ++_pedido;
    final r = await db.simularCalculo(
      cursoId: widget.cursoId,
      periodo: widget.periodo,
      columnaId: widget.columnaId,
      calculo: c,
      cfg: widget.cfg,
      escala: widget.salida.id,
      config: config,
    );
    if (mounted && n == _pedido) setState(() => _muestra = r);
  }

  ColumnaDato get _propia {
    // Una columna nueva va al final: todas quedan antes que ella.
    final yo = _todas.where((x) => x.id == widget.columnaId).firstOrNull;
    return ColumnaDato(
      id: widget.columnaId ?? -1,
      codigo: '',
      periodo: widget.periodo,
      orden: yo?.orden ?? 1 << 30,
      fijada: yo?.fijada ?? false,
      tipo: 'calculada',
      escala: widget.salida,
    );
  }

  List<ColumnaDato> get _entran => columnasDelCalculo(
    c,
    _propia,
    _todas,
    recuperaciones: _recuperaciones,
  );

  void _set(Calculo n) => widget.onCambio(n);

  Widget _etiqueta(String t) => Padding(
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

  /// Ícono y color de cada tipo de cálculo.
  static (KipuIcono, Color) _deTipo(TipoCalculo t) => switch (t) {
    TipoCalculo.promedio => (KipuIcono.promedio, const Color(0xFF2F7BFF)),
    TipoCalculo.nivel => (KipuIcono.notas, const Color(0xFF8B5CF6)),
    TipoCalculo.suma => (KipuIcono.agregar, const Color(0xFF12C27E)),
    TipoCalculo.maxima => (KipuIcono.arriba, const Color(0xFF14AEEF)),
    TipoCalculo.minima => (KipuIcono.abajo, const Color(0xFFFF9500)),
    TipoCalculo.formula => (KipuIcono.calculadora, const Color(0xFFFF3B7F)),
  };

  Widget _chip(
    String t,
    bool on,
    VoidCallback tap, [
    (KipuIcono, Color)? icono,
  ]) => ChoiceChip(
    avatar: icono == null ? null : Cuadrito(icono.$1, icono.$2, tam: 24),
    label: Text(t),
    selected: on,
    showCheckmark: false,
    selectedColor: Color.lerp(base, Colors.white, .85),
    backgroundColor: Colors.white,
    side: BorderSide(color: on ? base : _linea),
    labelStyle: TextStyle(
      fontWeight: on ? FontWeight.w600 : FontWeight.w400,
      color: KipuColores.tinta,
    ),
    onSelected: (_) => tap(),
  );

  @override
  Widget build(BuildContext context) {
    final letras = !widget.salida.numerica;
    final tipos = [
      TipoCalculo.promedio,
      if (letras) TipoCalculo.nivel,
      TipoCalculo.suma,
      TipoCalculo.maxima,
      TipoCalculo.minima,
      TipoCalculo.formula,
    ];
    final entran = _entran;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _etiqueta('¿Qué calcula?'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in tipos)
              _chip(t.nombre, c.tipo == t, () {
                var n = c.copiar(tipo: t);
                if (t == TipoCalculo.formula && c.formula.isEmpty) {
                  n = n.copiar(seleccion: Seleccion.todas);
                }
                _set(n);
              }, _deTipo(t)),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 2),
          child: Text(
            c.tipo.ayuda,
            style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
          ),
        ),
        if (letras && c.tipo == TipoCalculo.promedio)
          _Aviso(
            base: base,
            texto:
                'El Minedu pide no promediar letras. Para AD, A, B, C usa '
                '«Nivel de la competencia»; si promedias, las letras se '
                'convierten con las equivalencias (AD = 19, A = 15…).',
          ),
        if (c.tipo == TipoCalculo.nivel) ...[
          _etiqueta('¿Cómo se decide el nivel?'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in ModoNivel.values)
                _chip(m.nombre, c.nivel == m, () => _set(c.copiar(nivel: m))),
            ],
          ),
          if (c.nivel == ModoNivel.sugerida)
            const Padding(
              padding: EdgeInsets.only(top: 6, left: 2),
              child: Text(
                'Kipu pone la más frecuente; toca una celda para confirmarla o '
                'cambiarla.',
                style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
              ),
            ),
        ],
        if (c.tipo == TipoCalculo.formula)
          _Formula(
            tokens: c.formula,
            columnas: [
              for (final x in _todas)
                if (x.periodo == widget.periodo &&
                    x.tipo != 'calculada' &&
                    x.id != widget.columnaId)
                  x,
            ],
            base: base,
            onCambio: (t) => _set(c.copiar(formula: t)),
          )
        else ...[
          _etiqueta('¿Qué columnas entran?'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(
                'Las anteriores',
                c.seleccion == Seleccion.anteriores,
                () => _set(c.copiar(seleccion: Seleccion.anteriores)),
              ),
              _chip(
                'Todas las del periodo',
                c.seleccion == Seleccion.todas,
                () => _set(c.copiar(seleccion: Seleccion.todas)),
              ),
              _chip('Por tipo', c.seleccion == Seleccion.porTipo, _elegirTipo),
              _chip(
                'Por competencia',
                c.seleccion == Seleccion.porCompetencia,
                _elegirCompetencia,
              ),
              _chip('Elegir', c.seleccion == Seleccion.manual, _elegirColumnas),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 2),
            child: Text(
              entran.isEmpty
                  ? 'Todavía no hay columnas que entren en el cálculo.'
                  : 'Entran ${entran.length}: '
                        '${entran.map((x) => x.periodo == widget.periodo ? x.codigo : '${x.codigo} (${x.periodo}.°)').join(', ')}'
                        '${c.seleccion == Seleccion.todas ? '. Las que crees después también entran.' : ''}'
                        '${c.seleccion == Seleccion.anteriores ? '. Las que agregues a su izquierda también entran.' : ''}',
              style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
            ),
          ),
          if (c.tipo == TipoCalculo.promedio) ...[
            const SizedBox(height: 12),
            _Grupos(
              calculo: c,
              columnas: entran,
              base: base,
              onCambio: _set,
            ),
          ],
        ],
        _etiqueta('Notas vacías'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in SinNota.values)
              _chip(s.nombre, c.sinNota == s, () => _set(c.copiar(sinNota: s))),
          ],
        ),
        if (c.tipo == TipoCalculo.formula && c.sinNota == SinNota.noCuenta)
          const Padding(
            padding: EdgeInsets.only(top: 6, left: 2),
            child: Text(
              'En una fórmula, una nota vacía vale 0.',
              style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
            ),
          ),
        _etiqueta('Así queda'),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Color.lerp(base, Colors.white, .93),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                calculoEnPalabras(c, c.tipo == TipoCalculo.formula ? _todas : entran),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (c.tipo == TipoCalculo.formula &&
                  validarFormula(c.formula) != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    validarFormula(c.formula)!,
                    style: const TextStyle(fontSize: 12.5, color: _rojo),
                  ),
                ),
              const SizedBox(height: 8),
              if (_muestra == null)
                const Text(
                  'Calculando…',
                  style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
                )
              else if (_muestra!.isEmpty)
                const Text(
                  'Cuando haya estudiantes con notas verás aquí el resultado.',
                  style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
                )
              else
                for (final (e, d) in _muestra!)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 46,
                          child: Text(
                            (d.valor ?? '—').replaceAll('.', ','),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: base,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${tituloNombre(e.apellidos)}, ${e.nombres}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                d.resumen,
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
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _elegirTipo() async {
    final prefijos = <String>[];
    for (final x in _todas) {
      if (x.periodo != widget.periodo || x.tipo == 'calculada') continue;
      final p = prefijoDe(x.codigo);
      if (!prefijos.contains(p)) prefijos.add(p);
    }
    if (prefijos.isEmpty) return _sinColumnas();
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('¿Qué tipo de columnas?'),
        children: [
          for (final p in prefijos)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${nombreGrupo(p)} · códigos que empiezan con $p',
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                  if (c.seleccion == Seleccion.porTipo && c.filtro == p)
                    KipuIcon(KipuIcono.check, size: 20, color: base),
                ],
              ),
            ),
        ],
      ),
    );
    if (r != null) _set(c.copiar(seleccion: Seleccion.porTipo, filtro: r));
  }

  Future<void> _elegirCompetencia() async {
    final ids = <String>{
      for (final x in _todas)
        if (x.periodo == widget.periodo && x.competencia.isNotEmpty) x.competencia,
    }.toList();
    if (ids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Ninguna columna del periodo tiene competencia. Se asigna al usar '
            'un instrumento de la colección CNEB.',
          ),
        ),
      );
      return;
    }
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('¿Qué competencia?'),
        children: [
          for (final id in ids)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, id),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      competenciaPorId(id)?.nombre ?? id,
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                  if (c.seleccion == Seleccion.porCompetencia && c.filtro == id)
                    KipuIcon(KipuIcono.check, size: 20, color: base),
                ],
              ),
            ),
        ],
      ),
    );
    if (r != null) {
      _set(c.copiar(seleccion: Seleccion.porCompetencia, filtro: r));
    }
  }

  void _sinColumnas() => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Primero crea columnas de notas en el periodo.')),
  );

  Future<void> _elegirColumnas() async {
    final disponibles = [
      for (final x in _todas)
        if (x.id != widget.columnaId &&
            !_recuperaciones.contains(x.id) &&
            !(x.tipo == 'calculada' && x.periodo == widget.periodo))
          x,
    ];
    if (disponibles.isEmpty) return _sinColumnas();
    final elegidas = {
      ...(c.seleccion == Seleccion.manual
          ? c.columnas
          : [for (final x in _entran) x.id]),
    };
    final periodos = _config?.periodos ?? const <Periodo>[];
    String nombrePeriodo(int p) =>
        p >= 1 && p <= periodos.length ? periodos[p - 1].nombre : '$p.° periodo';
    final r = await showDialog<Set<int>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final porPeriodo = <int, List<ColumnaDato>>{};
          for (final x in disponibles) {
            (porPeriodo[x.periodo] ??= []).add(x);
          }
          // Primero el periodo en el que se está.
          final ps = porPeriodo.keys.toList()
            ..sort((a, b) {
              if (a == widget.periodo) return -1;
              if (b == widget.periodo) return 1;
              return a.compareTo(b);
            });
          return AlertDialog(
            title: const Text('Elige las columnas'),
            contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
            content: SizedBox(
              width: 440,
              child: ListView(
                shrinkWrap: true,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      '${elegidas.length == 1 ? '1 elegida' : '${elegidas.length} elegidas'}. '
                      'Puedes usar columnas de '
                      'otros periodos, por ejemplo para el promedio anual.',
                      style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
                    ),
                  ),
                  for (final p in ps) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 4, 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              nombrePeriodo(p),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: base,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() {
                              final ids = [for (final x in porPeriodo[p]!) x.id];
                              if (ids.every(elegidas.contains)) {
                                elegidas.removeAll(ids);
                              } else {
                                elegidas.addAll(ids);
                              }
                            }),
                            child: Text(
                              porPeriodo[p]!.every(
                                    (x) => elegidas.contains(x.id),
                                  )
                                  ? 'Quitar todas'
                                  : 'Elegir todas',
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final x in porPeriodo[p]!)
                      CheckboxListTile(
                        dense: true,
                        value: elegidas.contains(x.id),
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          x.tema.isEmpty ? x.codigo : '${x.codigo} · ${x.tema}',
                        ),
                        subtitle: x.tipo == 'calculada'
                            ? const Text('Calculada')
                            : null,
                        onChanged: (on) => setState(() {
                          if (on == true) {
                            elegidas.add(x.id);
                          } else {
                            elegidas.remove(x.id);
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
                onPressed: elegidas.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, elegidas),
                child: const Text('Listo'),
              ),
            ],
          );
        },
      ),
    );
    if (r != null) {
      _set(c.copiar(seleccion: Seleccion.manual, columnas: r.toList()));
    }
  }
}

class _Aviso extends StatelessWidget {
  final String texto;
  final Color base;
  const _Aviso({required this.texto, required this.base});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4E0),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      texto,
      textAlign: TextAlign.justify,
      style: const TextStyle(fontSize: 12.5, height: 1.35),
    ),
  );
}

/// Pesos por grupo: «Exámenes 40 % · Prácticas 30 % · Tareas 30 %».
class _Grupos extends StatefulWidget {
  final Calculo calculo;
  final List<ColumnaDato> columnas;
  final Color base;
  final ValueChanged<Calculo> onCambio;
  const _Grupos({
    required this.calculo,
    required this.columnas,
    required this.base,
    required this.onCambio,
  });

  @override
  State<_Grupos> createState() => _GruposState();
}

class _GruposState extends State<_Grupos> {
  /// Sube al quitar o sugerir grupos, para que los campos muestren los nuevos.
  int _vez = 0;

  static const _margenCampo = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 12,
  );

  @override
  Widget build(BuildContext context) {
    final _Grupos(calculo: c, :columnas, :base, :onCambio) = widget;
    void rehacer(List<GrupoPeso> g) {
      _vez++;
      onCambio(c.copiar(grupos: g));
    }

    final grupos = c.grupos;
    final total = totalPesos(grupos);
    final sinGrupo = [
      for (final x in columnas)
        if (!grupos.any((g) => g.prefijo.toUpperCase() == prefijoDe(x.codigo))) x,
    ];
    void grupo(int i, GrupoPeso g) =>
        onCambio(c.copiar(grupos: [...grupos]..[i] = g));
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _linea, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              KipuIcon(KipuIcono.promedio, size: 22, color: base),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pesos por grupo',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Ej. Exámenes 40 %, Prácticas 30 %, Tareas 30 %',
                      style: TextStyle(fontSize: 12, color: KipuColores.gris),
                    ),
                  ],
                ),
              ),
              Switch(
                value: c.porGrupos,
                activeThumbColor: Colors.white,
                activeTrackColor: base,
                onChanged: (on) => onCambio(
                  c.copiar(
                    porGrupos: on,
                    grupos: on && grupos.isEmpty
                        ? gruposSugeridos(columnas)
                        : grupos,
                  ),
                ),
              ),
            ],
          ),
          if (c.porGrupos) ...[
            const SizedBox(height: 14),
            for (final (i, g) in grupos.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: TextFormField(
                        key: ValueKey('gn-$i-$_vez'),
                        initialValue: g.nombre,
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: _margenCampo,
                          labelText: 'Grupo',
                        ),
                        onChanged: (t) => grupo(i, g.copiar(nombre: t)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        key: ValueKey('gp-$i-$_vez'),
                        initialValue: g.prefijo,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: _margenCampo,
                          labelText: 'Código',
                          hintText: 'EX',
                        ),
                        onChanged: (t) =>
                            grupo(i, g.copiar(prefijo: t.trim().toUpperCase())),
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 78,
                      child: TextFormField(
                        key: ValueKey('gw-$i-$_vez'),
                        initialValue: numeroGuardado(g.peso, 1),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: _margenCampo,
                          suffixText: '%',
                        ),
                        onChanged: (t) {
                          final n = double.tryParse(t.replaceAll(',', '.'));
                          if (n != null && n >= 0) grupo(i, g.copiar(peso: n));
                        },
                      ),
                    ),
                    IconButton(
                      tooltip: 'Quitar grupo',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => rehacer([...grupos]..removeAt(i)),
                      icon: const KipuIcon(
                        KipuIcono.borrar,
                        size: 18,
                        color: KipuColores.gris,
                      ),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                KipuIcon(
                  (total - 100).abs() < .01 ? KipuIcono.check : KipuIcono.aviso,
                  size: 18,
                  color: (total - 100).abs() < .01 ? _verde : const Color(0xFFB86E00),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    (total - 100).abs() < .01
                        ? 'Total: 100 %'
                        : 'Total: ${numeroGuardado(total, 1).replaceAll('.', ',')} %. '
                              'Kipu usará los pesos en proporción.',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
            if (sinGrupo.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'No entran porque su código no coincide con ningún grupo: '
                  '${sinGrupo.map((x) => x.codigo).join(', ')}.',
                  style: const TextStyle(fontSize: 12.5, color: _rojo),
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Accion(
                  KipuIcono.agregar,
                  'Agregar grupo',
                  ColorAccion.agregar,
                  () => rehacer([
                    ...grupos,
                    // Propone lo que falta para llegar a 100 %.
                    GrupoPeso('', '', total < 100 ? 100 - total : 0),
                  ]),
                ),
                _Accion(
                  KipuIcono.dado,
                  'Sugerir según los códigos',
                  ColorAccion.subir,
                  () => rehacer(gruposSugeridos(columnas)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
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
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            KipuIcon(icono, size: 16, color: color),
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

/// Constructor de fórmulas: fichas con las columnas y un teclado.
class _Formula extends StatelessWidget {
  final List<String> tokens;
  final List<ColumnaDato> columnas;
  final Color base;
  final ValueChanged<List<String>> onCambio;
  const _Formula({
    required this.tokens,
    required this.columnas,
    required this.base,
    required this.onCambio,
  });

  void _poner(String t) => onCambio(ponerEnFormula(tokens, t));

  @override
  Widget build(BuildContext context) {
    final codigos = {for (final x in columnas) x.id: x.codigo};
    Widget tecla(String t, {String? ver, Color? color, double flex = 1}) =>
        Expanded(
          flex: (flex * 10).round(),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Material(
              color: color ?? Colors.white,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _poner(t),
                child: Container(
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _linea),
                  ),
                  child: Text(
                    ver ?? t,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    final op = Color.lerp(base, Colors.white, .88);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: base, width: 1.5),
          ),
          child: Row(
            children: [
              Expanded(
                child: tokens.isEmpty
                    ? const Text(
                        'Toca una columna y luego las operaciones',
                        style: TextStyle(color: KipuColores.gris),
                      )
                    : Text(
                        formulaTexto(tokens, codigos),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
              IconButton(
                tooltip: 'Borrar lo último',
                onPressed: tokens.isEmpty
                    ? null
                    : () => onCambio(borrarDeFormula(tokens)),
                icon: const KipuIcon(
                  KipuIcono.deshacer,
                  color: KipuColores.tinta,
                ),
              ),
              IconButton(
                tooltip: 'Borrar todo',
                onPressed: tokens.isEmpty ? null : () => onCambio(const []),
                icon: const KipuIcon(KipuIcono.borrar, color: _rojo, size: 20),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Columnas (su nota sobre 20)',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: KipuColores.gris,
          ),
        ),
        const SizedBox(height: 6),
        if (columnas.isEmpty)
          const Text(
            'Primero crea columnas de notas en el periodo.',
            style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final x in columnas)
                ActionChip(
                  label: Text(x.codigo),
                  tooltip: x.tema.isEmpty ? null : x.tema,
                  backgroundColor: Color.lerp(base, Colors.white, .9),
                  side: BorderSide.none,
                  labelStyle: TextStyle(fontWeight: FontWeight.w700, color: base),
                  onPressed: () => _poner('c:${x.id}'),
                ),
            ],
          ),
        const SizedBox(height: 10),
        Row(children: [tecla('7'), tecla('8'), tecla('9'), tecla('/', ver: '÷', color: op), tecla('(', color: op)]),
        Row(children: [tecla('4'), tecla('5'), tecla('6'), tecla('*', ver: '×', color: op), tecla(')', color: op)]),
        Row(children: [tecla('1'), tecla('2'), tecla('3'), tecla('-', ver: '−', color: op), tecla('.', ver: ',')]),
        Row(children: [tecla('0', flex: 3), tecla('+', color: op), const Spacer()]),
        const Padding(
          padding: EdgeInsets.only(top: 6, left: 2),
          child: Text(
            'Ejemplo: (F1 + F2) ÷ 2 × 0,4 + EX1 × 0,6. El resultado se toma '
            'sobre 20 y se pasa a la escala de la columna.',
            style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
          ),
        ),
      ],
    );
  }
}

/// Ventana con el detalle de cómo salió la nota calculada de un estudiante.
/// En «Kipu sugiere y tú confirmas» deja elegir la nota final.
Future<void> mostrarDesglose(
  BuildContext context, {
  required RegistroColumna columna,
  required Estudiante estudiante,
  required Escala escala,
  required ConfigColumna cfg,
  required String? actual,
  required Color base,
}) async {
  final anio = await db.verAnioActivo().first;
  final config = await db.verConfigAcademica(anio).first;
  final d = await db.desgloseCalculo(
    columna: columna,
    estudiante: estudiante,
    config: config,
  );
  final confirmadas = await db.leerNotasConfirmadas(columna.id);
  if (!context.mounted) return;
  final calculo = cfg.calculo ?? const Calculo();
  final sugerida =
      calculo.tipo == TipoCalculo.nivel && calculo.nivel == ModoNivel.sugerida;
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      insetPadding: const EdgeInsets.all(16),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
      title: Row(
        children: [
          Cuadrito(KipuIcono.calculadora, base, tam: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${tituloNombre(estudiante.apellidos)}, ${estudiante.nombres}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  [
                    columna.codigo,
                    if ((columna.tema ?? '').isNotEmpty) columna.tema!,
                  ].join(' · '),
                  style: const TextStyle(fontSize: 13, color: KipuColores.gris),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cerrar',
            onPressed: () => Navigator.pop(ctx),
            icon: const KipuIcon(
              KipuIcono.cerrar,
              size: 20,
              color: KipuColores.gris,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    (actual ?? '—').replaceAll('.', ','),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: base,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      d?.resumen ?? 'Sin datos',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
              if (sugerida && confirmadas.containsKey(estudiante.id))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Confirmada por ti. Kipu sugiere: ${d?.valor ?? '—'}',
                    style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
                  ),
                ),
              const Divider(height: 22),
              for (final (etq, v) in d?.lineas ?? const <(String, String)>[])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(child: Text(etq, style: const TextStyle(fontSize: 13.5))),
                      Text(
                        v,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: v == 'sin nota' ? KipuColores.gris : KipuColores.tinta,
                        ),
                      ),
                    ],
                  ),
                ),
              if (sugerida) ...[
                const Divider(height: 22),
                const Text(
                  'Confirma o cambia el nivel:',
                  style: TextStyle(fontSize: 13, color: KipuColores.gris),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final v in escala.valores)
                      ChoiceChip(
                        label: Text(v.codigo),
                        selected: actual == v.codigo,
                        showCheckmark: false,
                        selectedColor: Color(v.color),
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: actual == v.codigo ? Colors.white : Color(v.color),
                        ),
                        onSelected: (_) => Navigator.pop(ctx, v.codigo),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (sugerida && confirmadas.containsKey(estudiante.id))
          TextButton(
            onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('Usar la sugerida'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
  if (r == null) return;
  await db.confirmarNota(columna.id, estudiante.id, r.isEmpty ? null : r);
  await db.actualizarAutomaticas(
    cursoId: columna.cursoId,
    periodo: columna.periodo,
    config: config,
  );
}
