part of 'diario.dart';

// Días trabajados: salen solos de la asistencia y se corrigen a mano. Datos
// en data/dias_trabajo.dart y PDF en dias_trabajo_exportar.dart.

const _tonoTrabajo = Color(0xFF0E9AA7);
const _porConfirmar = Color(0xFFE9A23B);
const _rojoFeriado = Color(0xFFE5484D);

/// Color de un motivo: rojo el feriado, morado los demás.
Color _colorMotivo(String? m) =>
    m == 'feriado' ? _rojoFeriado : KipuColores.morado;

class DiasTrabajo extends StatefulWidget {
  const DiasTrabajo({super.key});

  @override
  State<DiasTrabajo> createState() => DiasTrabajoState();
}

class DiasTrabajoState extends State<DiasTrabajo> {
  late DateTime _mes;
  late Stream<Map<int, List<DiaTrabajo>>> _dias;

  @override
  void initState() {
    super.initState();
    final hoy = DateTime.now();
    _ver(DateTime(hoy.year, hoy.month));
  }

  void _ver(DateTime mes) {
    _mes = mes;
    _dias = db.verDiasTrabajo(mes, DateTime(mes.year, mes.month + 1, 0));
  }

  void marcarHoy() => _abrir(claveFecha(DateTime.now()));

  Future<void> _abrir(String fecha) {
    final filtro = FiltroDiario.de(context)!;
    return hojaDiario<void>(
      context,
      _EditarDia(
        fecha: fecha,
        colegios: [
          for (final c in filtro.colegios)
            if (filtro.muestra(c.id)) c,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtro = FiltroDiario.de(context)!;
    return StreamBuilder<Map<int, List<DiaTrabajo>>>(
      stream: _dias,
      builder: (context, snap) {
        // Mientras carga otro mes no se muestran los días del anterior.
        final clave = claveFecha(_mes).substring(0, 7);
        final porColegio = {
          for (final c in filtro.colegios)
            if (filtro.muestra(c.id))
              if (snap.data?[c.id] case final l?
                  when l.isNotEmpty && l.first.fecha.startsWith(clave))
                c: l,
        };
        final calendario = _calendario(filtro, porColegio);
        final resumen = [
          for (final MapEntry(key: c, value: l) in porColegio.entries)
            _ResumenTrabajo(c, _mes, l, color: filtro.colorDe(c.id)),
        ];
        return LayoutBuilder(
          builder: (context, caja) => caja.maxWidth >= 820
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 400,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(bottom: 96),
                          child: calendario,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.only(bottom: 96),
                          children: resumen,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  children: [
                    calendario,
                    const SizedBox(height: 14),
                    ...resumen,
                  ],
                ),
        );
      },
    );
  }

  Widget _calendario(
    FiltroDiario filtro,
    Map<Colegio, List<DiaTrabajo>> porColegio,
  ) {
    final dias = DateUtils.getDaysInMonth(_mes.year, _mes.month);
    final vacios = _mes.weekday - 1;
    final filas = ((vacios + dias) / 7).ceil();
    final hoy = DateUtils.dateOnly(DateTime.now());

    Widget celda(int n) {
      if (n < 1 || n > dias) return const SizedBox(height: 50);
      final d = DateTime(_mes.year, _mes.month, n);
      final en = [
        for (final MapEntry(key: c, value: l) in porColegio.entries)
          (c, l[n - 1]),
      ];
      final trabajados = [
        for (final (c, x) in en)
          if (x.trabajado) c,
      ];
      final falta = trabajados.isEmpty && en.any((x) => x.$2.porConfirmar);
      final lleno = trabajados.isNotEmpty;
      final motivos = {
        if (!lleno && !falta)
          for (final x in en) ?x.$2.motivo,
      };
      final motivo = motivos.contains('feriado')
          ? 'feriado'
          : motivos.firstOrNull;
      return Padding(
        padding: const EdgeInsets.all(2),
        child: Semantics(
          button: true,
          label: lleno
              ? 'Trabajado'
              : falta
              ? 'Por confirmar'
              : motivosTrabajo[motivo],
          child: Material(
            color: lleno
                ? _tonoTrabajo
                : falta
                ? Color.lerp(_porConfirmar, Colors.white, .8)
                : motivo != null
                ? Color.lerp(_colorMotivo(motivo), Colors.white, .84)
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: d == hoy
                  ? BorderSide(
                      color: lleno ? KipuColores.tinta : _tonoTrabajo,
                      width: 1.6,
                    )
                  : BorderSide.none,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _abrir(claveFecha(d)),
              child: SizedBox(
                height: 46,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$n',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: lleno || motivo != null
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: lleno
                            ? Colors.white
                            : falta
                            ? const Color(0xFF8A5A0B)
                            : motivo != null
                            ? Color.lerp(_colorMotivo(motivo), Colors.black, .2)
                            : d.weekday > 5
                            ? KipuColores.gris
                            : KipuColores.tinta,
                      ),
                    ),
                    if (falta)
                      const Text(
                        '?',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF8A5A0B),
                        ),
                      )
                    else if (porColegio.length > 1 && lleno)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final c in trabajados.take(3))
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(
                                left: 1,
                                right: 1,
                                top: 3,
                              ),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: filtro.colorDe(c.id),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.3,
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget leyenda(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 6),
        Text(t, style: const TextStyle(fontSize: 12.5)),
      ],
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _BotonMes(
                tooltip: 'Mes anterior',
                icono: KipuIcono.izquierda,
                onTap: () =>
                    setState(() => _ver(DateTime(_mes.year, _mes.month - 1))),
              ),
              Expanded(
                child: Text(
                  _mayus(DateFormat('MMMM yyyy', 'es_PE').format(_mes)),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _BotonMes(
                tooltip: 'Mes siguiente',
                icono: KipuIcono.derecha,
                onTap: () =>
                    setState(() => _ver(DateTime(_mes.year, _mes.month + 1))),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final l in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
                Expanded(
                  child: Text(
                    l,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: KipuColores.gris,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var f = 0; f < filas; f++)
            Row(
              children: [
                for (var k = 0; k < 7; k++)
                  Expanded(child: celda(f * 7 + k - vacios + 1)),
              ],
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              leyenda(_tonoTrabajo, 'Trabajado'),
              leyenda(
                Color.lerp(_porConfirmar, Colors.white, .6)!,
                'Tenías clase y no hay registro',
              ),
              leyenda(Color.lerp(_rojoFeriado, Colors.white, .5)!, 'Feriado'),
              leyenda(
                Color.lerp(KipuColores.morado, Colors.white, .5)!,
                'No trabajaste',
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Se marca solo al tomar asistencia, y los feriados también. Toca '
            'un día para cambiarlo o poner el motivo.',
            style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
          ),
        ],
      ),
    );
  }
}

/// Total del mes en un colegio, con sus fechas.
class _ResumenTrabajo extends StatelessWidget {
  final Colegio colegio;
  final DateTime mes;
  final List<DiaTrabajo> dias;
  final Color color;
  const _ResumenTrabajo(
    this.colegio,
    this.mes,
    this.dias, {
    required this.color,
  });

  String get _mes => DateFormat('MMMM yyyy', 'es_PE').format(mes);

  Future<void> _pdf(BuildContext context) async {
    final docente = await db.leerAjuste('nombre') ?? '';
    final firma = await db.leerFirmaDocente();
    if (!context.mounted) return;
    await descargarArchivo(
      context,
      nombre: 'Días trabajados ${colegio.nombre} $_mes',
      tipo: TipoArchivo.pdf,
      que: 'Días trabajados',
      crear: () => pdfDiasTrabajo(
        colegio: colegio.nombre,
        mes: mes,
        dias: dias,
        docente: docente,
        firma: firma,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = [
      for (final d in dias)
        if (d.trabajado) d,
    ];
    final minutos = l.fold(0, (s, d) => s + d.minutos);
    final faltan = dias.where((d) => d.porConfirmar).length;
    final ausencias = [
      for (final d in dias)
        if (d.ausencia) d,
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  colegio.nombre,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: l.length == 1 ? '1 día' : '${l.length} días',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: _tonoTrabajo,
                  ),
                ),
                if (minutos > 0)
                  TextSpan(
                    text: '  ·  ${textoMinutos(minutos)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: KipuColores.gris,
                    ),
                  ),
              ],
            ),
          ),
          if (l.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final d in l)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Color.lerp(_tonoTrabajo, Colors.white, .88),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      DateFormat(
                        'EEE d',
                        'es_PE',
                      ).format(DateTime.parse(d.fecha)).replaceAll('.', ''),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color.lerp(_tonoTrabajo, Colors.black, .35),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (ausencias.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'No trabajados',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: KipuColores.gris,
              ),
            ),
            for (final d in ausencias)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: DateFormat(
                          'EEE d',
                          'es_PE',
                        ).format(DateTime.parse(d.fecha)).replaceAll('.', ''),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color.lerp(
                            _colorMotivo(d.motivo),
                            Colors.black,
                            .2,
                          ),
                        ),
                      ),
                      TextSpan(text: '  ${d.textoMotivo}'),
                    ],
                  ),
                  style: const TextStyle(fontSize: 13.5),
                ),
              ),
          ],
          if (faltan > 0) ...[
            const SizedBox(height: 10),
            Text(
              faltan == 1
                  ? 'Hay 1 día con clase en tu horario y sin registro. Tócalo '
                        'en el calendario para decir si trabajaste.'
                  : 'Hay $faltan días con clase en tu horario y sin registro. '
                        'Tócalos en el calendario para decir si trabajaste.',
              style: const TextStyle(fontSize: 13, color: Color(0xFF8A5A0B)),
            ),
          ],
          if (l.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Material(
                color: Color.lerp(ColorAccion.pdf, Colors.white, .88),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _pdf(context),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Cuadrito(
                          KipuIcono.descargar,
                          ColorAccion.pdf,
                          tam: 28,
                        ),
                        const SizedBox(width: 9),
                        Text(
                          'Descargar PDF',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Color.lerp(
                              ColorAccion.pdf,
                              Colors.black,
                              .35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Un día: si trabajó en cada colegio, cuántas horas y una nota.
class _EditarDia extends StatefulWidget {
  final String fecha;
  final List<Colegio> colegios;
  const _EditarDia({required this.fecha, required this.colegios});

  @override
  State<_EditarDia> createState() => _EditarDiaState();
}

class _EditarDiaState extends State<_EditarDia> {
  Map<int, DiaTrabajo>? _dias;
  final _trabajo = <int, bool>{};
  final _motivo = <int, String?>{};
  final _horas = <int, TextEditingController>{};
  final _notas = <int, TextEditingController>{};
  final _errores = <int>{};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    for (final c in [..._horas.values, ..._notas.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    final f = DateTime.parse(widget.fecha);
    final r = await db.verDiasTrabajo(f, f).first;
    if (!mounted) return;
    setState(() {
      _dias = {for (final c in widget.colegios) c.id: ?r[c.id]?.firstOrNull};
      for (final MapEntry(key: id, value: d) in _dias!.entries) {
        _trabajo[id] = d.trabajado;
        _motivo[id] = d.marca.motivo ?? (d.feriado == null ? null : 'feriado');
        final m = d.marca.minutos ?? d.minutosHorario;
        _horas[id] = TextEditingController(text: m == 0 ? '' : _reloj(m));
        _notas[id] = TextEditingController(text: d.marca.nota);
      }
    });
  }

  static String _reloj(int m) =>
      m % 60 == 0 ? '${m ~/ 60}' : '${m ~/ 60}:${'${m % 60}'.padLeft(2, '0')}';

  Future<void> _guardar() async {
    final nuevas = <int, MarcaDia>{};
    _errores.clear();
    for (final MapEntry(key: id, value: d) in _dias!.entries) {
      final si = _trabajo[id]!;
      final t = _horas[id]!.text.trim();
      final m = t.isEmpty ? null : leerHoras(t);
      if (si && t.isNotEmpty && m == null) _errores.add(id);
      final deFeriado = d.feriado != null && _motivo[id] == 'feriado';
      nuevas[id] = MarcaDia(
        motivo: si || deFeriado ? null : _motivo[id],
        // Lo que coincide con la asistencia no se guarda. Un «no» se guarda
        // si había clase, para que deje de preguntar.
        trabajo: si != d.registrado || (!si && d.minutosHorario > 0)
            ? si
            : null,
        minutos: si && m != d.minutosHorario ? m : null,
        nota: _notas[id]!.text.trim(),
      );
    }
    if (_errores.isNotEmpty) {
      setState(() {});
      return;
    }
    for (final MapEntry(key: id, value: m) in nuevas.entries) {
      // Un día futuro o que no tocó no se marca como «no trabajado».
      final d = _dias![id]!;
      final sinTocar = _trabajo[id] == d.trabajado && !d.porConfirmar;
      await db.marcarTrabajo(
        id,
        widget.fecha,
        sinTocar
            ? MarcaDia(
                trabajo: d.marca.trabajo,
                minutos: m.minutos,
                nota: m.nota,
                motivo: m.motivo,
              )
            : m,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final dias = _dias;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CabezaDiario(
          icono: KipuIcono.calendario,
          color: _tonoTrabajo,
          titulo: fechaLarga(DateTime.parse(widget.fecha)),
          subtitulo: '¿Trabajaste este día?',
        ),
        if (dias != null) ...[
          if (dias.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text('Primero crea tu colegio en Mis cursos.'),
            ),
          for (final c in widget.colegios)
            if (dias[c.id] case final d?) ..._colegio(c, d),
          const SizedBox(height: 18),
          if (dias.isNotEmpty)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _tonoTrabajo,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _guardar,
              child: const Text('Guardar'),
            ),
        ],
      ],
    );
  }

  List<Widget> _colegio(Colegio c, DiaTrabajo d) {
    final si = _trabajo[c.id]!;
    return [
      RotuloDiario(c.nombre),
      ChipsDiario<bool>(
        opciones: const [(true, 'Sí trabajé'), (false, 'No trabajé')],
        valor: si,
        colorDe: (v) => v ? _tonoTrabajo : KipuColores.gris,
        onCambio: (v) => setState(() => _trabajo[c.id] = v),
      ),
      if (d.registrado)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'Ese día registraste asistencia o una clase.',
            style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
          ),
        ),
      if (d.feriado case final f?)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Feriado: $f',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _rojoFeriado,
            ),
          ),
        ),
      if (!si) ...[
        const RotuloDiario('Motivo'),
        ChipsDiario<String>(
          opciones: [for (final e in motivosTrabajo.entries) (e.key, e.value)],
          valor: _motivo[c.id] ?? '',
          colorDe: _colorMotivo,
          onCambio: (v) =>
              setState(() => _motivo[c.id] = _motivo[c.id] == v ? null : v),
        ),
      ],
      const SizedBox(height: 10),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (si) ...[
            SizedBox(
              width: 120,
              child: TextField(
                key: Key('horas-${c.id}'),
                controller: _horas[c.id],
                keyboardType: TextInputType.datetime,
                onChanged: (_) {
                  if (_errores.remove(c.id)) setState(() {});
                },
                decoration: InputDecoration(
                  labelText: 'Horas',
                  hintText: '4:30',
                  errorText: _errores.contains(c.id) ? 'Ej.: 4:30' : null,
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: TextField(
              key: Key('nota-${c.id}'),
              controller: _notas[c.id],
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Nota (opcional)',
                hintText: si ? 'Reemplazo, reunión…' : 'Detalle del motivo',
              ),
            ),
          ),
        ],
      ),
    ];
  }
}
