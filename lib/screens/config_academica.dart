import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/academico.dart';
import '../data/columnas.dart';
import '../data/evaluacion_db.dart';
import '../data/paises.dart';
import '../main.dart';
import '../theme.dart';
import '../data/cneb.dart' show competenciasCneb;
import '../widgets/calendario_rango.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/selector_color.dart';
import '../widgets/ventana.dart';
import 'competencias.dart';
import 'evaluacion.dart' show PantallaEvaluacion;

/// Configuración académica: año escolar, periodos y escalas de calificación,
/// con lo que viene listo según el país de los colegios.
class ConfigAcademicaPantalla extends StatelessWidget {
  const ConfigAcademicaPantalla({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: db.verAnioActivo(),
      builder: (context, snapAnio) {
        final anio = snapAnio.data ?? DateTime.now().year;
        return StreamBuilder<ConfigAcademica>(
          stream: db.verConfigAcademica(anio),
          builder: (context, snap) {
            final c = snap.data;
            return Scaffold(
              appBar: AppBar(
                title: Text(
                  MediaQuery.sizeOf(context).width < 600
                      ? 'Académica'
                      : 'Configuración académica',
                ),
                actions: [
                  if (c != null) _ChipAnio(c),
                  const SizedBox(width: 12),
                ],
              ),
              body: c == null
                  ? const Center(child: CircularProgressIndicator())
                  : _Contenido(c),
            );
          },
        );
      },
    );
  }
}

class _ChipAnio extends StatelessWidget {
  final ConfigAcademica c;
  const _ChipAnio(this.c);

  @override
  Widget build(BuildContext context) {
    final pais = paisPorCodigo(c.pais);
    final hoy = DateTime.now().year;
    return PopupMenuButton<int>(
      tooltip: 'Año escolar',
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (a) => db.guardarAjuste('anio_activo', '$a'),
      itemBuilder: (_) => [
        for (final a in [hoy - 1, hoy, hoy + 1])
          PopupMenuItem(value: a, child: Text('Año escolar $a')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${pais.bandera} ${c.anio}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: KipuColores.moradoOscuro,
              ),
            ),
            const SizedBox(width: 4),
            KipuIcon(
              KipuIcono.abajo,
              size: 18,
              color: KipuColores.moradoOscuro,
            ),
          ],
        ),
      ),
    );
  }
}

class _Contenido extends StatefulWidget {
  final ConfigAcademica c;
  const _Contenido(this.c);

  @override
  State<_Contenido> createState() => _ContenidoState();
}

class _ContenidoState extends State<_Contenido> {
  // Consultas que se crean una vez y no en cada redibujo.
  final _cantidadInstrumentos = Stream.fromFuture(db.prepararBiblioteca())
      .asyncExpand((_) => db.verBiblioteca())
      .map((l) => l.length);
  final _columnaDefecto = db.verAjuste(claveColumnaDefecto);

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final pais = paisPorCodigo(c.pais);
    final porDefecto = c.escalas
        .where((e) => e.id == c.escalaPorDefecto)
        .firstOrNull;
    final faltan = c.fechasFaltantes;
    final calendario = [
      _Tarjeta(
        icono: KipuIcono.calendario,
        color: const Color(0xFF4F5BD5),
        titulo: 'Año escolar',
        resumen: c.inicio != null && c.fin != null
            ? '${c.anio} · ${_corta(c.inicio!)} al ${_corta(c.fin!)}'
            : '${c.anio} · ${pais.nombre}',
        estado: c.inicio != null && c.fin != null
            ? const _Estado('Listo', _TipoEstado.listo)
            : const _Estado('Faltan fechas', _TipoEstado.falta),
        onTap: () => editarAnio(context, c),
      ),
      _Tarjeta(
        icono: KipuIcono.horario,
        color: const Color(0xFFF39C12),
        titulo: 'Periodos',
        resumen: [
          '${c.periodos.length} ${_plural(c.tipoPeriodo)}',
          if (c.periodoActual(DateTime.now()) case final n?)
            'ahora: ${c.periodos[n - 1].nombre}',
        ].join(' · '),
        estado: faltan == 0
            ? const _Estado('Listo', _TipoEstado.listo)
            : _Estado(
                faltan == 1 ? 'Falta 1 fecha' : 'Faltan $faltan fechas',
                _TipoEstado.falta,
              ),
        onTap: () => editarPeriodos(context, c),
      ),
    ];
    final evaluacion = [
      _Tarjeta(
        icono: KipuIcono.estrella,
        color: const Color(0xFFF5B400),
        titulo: 'Escalas de calificación',
        resumen: c.escalas.map((e) => e.nombre).join(', '),
        estado: _Estado(
          porDefecto == null
              ? '${c.escalas.length} escalas'
              : 'Por defecto: ${porDefecto.nombre}',
          _TipoEstado.listo,
        ),
        onTap: () => editarEscalas(context, c),
      ),
      // Cuántos instrumentos hay de verdad en la biblioteca.
      StreamBuilder<int>(
        stream: _cantidadInstrumentos,
        builder: (context, n) => _Tarjeta(
          icono: KipuIcono.notas,
          color: const Color(0xFFFF6B4A),
          titulo: 'Instrumentos de evaluación',
          resumen: 'Rúbricas, listas de cotejo y escalas de valoración',
          estado: n.data == null
              ? const _Estado('Tu biblioteca', _TipoEstado.listo)
              : n.data == 0
              ? const _Estado('Aún no tienes', _TipoEstado.falta)
              : _Estado(
                  n.data == 1
                      ? '1 en tu biblioteca'
                      : '${n.data} en tu biblioteca',
                  _TipoEstado.listo,
                ),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PantallaEvaluacion()),
          ),
        ),
      ),
      _Tarjeta(
        icono: KipuIcono.diana,
        color: const Color(0xFFE5566B),
        titulo: 'Competencias y criterios',
        resumen: 'Del ${pais.curriculo} por área',
        estado: _Estado(
          '${competenciasCneb.length} competencias',
          _TipoEstado.listo,
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PantallaCompetencias(curriculo: pais.curriculo),
          ),
        ),
      ),
      StreamBuilder<String?>(
        stream: _columnaDefecto,
        builder: (context, snap) {
          final d = columnaPorDefecto(snap.data);
          final aprueba = porDefecto?.aprueba;
          return _Tarjeta(
            icono: KipuIcono.promedio,
            color: const Color(0xFF3B8FE0),
            titulo: 'Promedio y redondeo',
            resumen: [
              d.decimales == 0
                  ? 'Sin decimales'
                  : '${d.decimales} decimal${d.decimales > 1 ? 'es' : ''}',
              'redondeo ${d.redondeo.nombre.toLowerCase()}',
              if (aprueba != null) 'aprueba con ${_numero(aprueba)}',
            ].join(' · '),
            // Lo que de verdad hace el redondeo elegido, no un «Listo» fijo.
            estado: _Estado(
              ejemploRedondeo(d.decimales, d.redondeo),
              _TipoEstado.listo,
            ),
            onTap: () => editarPromedio(context, c),
          );
        },
      ),
    ];
    return LayoutBuilder(
      builder: (context, caja) {
        final columnas = caja.maxWidth >= 640 ? 2 : 1;
        Widget grilla(List<Widget> hijos) => LayoutBuilder(
          builder: (context, c2) {
            const espacio = 14.0;
            final ancho = (c2.maxWidth - espacio * (columnas - 1)) / columnas;
            return Wrap(
              spacing: espacio,
              runSpacing: espacio,
              children: [
                for (final h in hijos) SizedBox(width: ancho, child: h),
              ],
            );
          },
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Todo lo que define cómo evalúas. Viene listo para '
                      '${pais.nombre}; solo revisa y completa lo que falta.',
                      style: const TextStyle(color: KipuColores.gris),
                    ),
                    const SizedBox(height: 16),
                    if (!c.configurado) ...[
                      _Aviso(onEmpezar: () => configurarAnio(context, c)),
                      const SizedBox(height: 6),
                    ],
                    const _Bloque('CALENDARIO'),
                    grilla(calendario),
                    const _Bloque('EVALUACIÓN'),
                    grilla(evaluacion),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

String _plural(String tipo) => '${tipo}s';

String _corta(String clave) => DateFormat(
  'd MMM',
  'es_PE',
).format(DateTime.parse(clave)).replaceAll('.', '');

class _Bloque extends StatelessWidget {
  final String texto;
  const _Bloque(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 0, 10),
    child: Text(
      texto,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1,
        color: KipuColores.gris,
      ),
    ),
  );
}

class _Aviso extends StatelessWidget {
  final VoidCallback onEmpezar;
  const _Aviso({required this.onEmpezar});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [KipuColores.morado, KipuColores.moradoOscuro],
        ),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Configura tu año en 3 pasos',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Año, periodos y escalas · 2 minutos',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: KipuColores.moradoOscuro,
            ),
            onPressed: onEmpezar,
            child: const Text('Empezar'),
          ),
        ],
      ),
    );
  }
}

enum _TipoEstado { listo, falta }

class _Estado {
  final String texto;
  final _TipoEstado tipo;
  const _Estado(this.texto, this.tipo);
}

class _Tarjeta extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String titulo;
  final String resumen;
  final _Estado estado;
  final VoidCallback? onTap;

  const _Tarjeta({
    required this.icono,
    required this.color,
    required this.titulo,
    required this.resumen,
    required this.estado,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (fondo, texto) = switch (estado.tipo) {
      _TipoEstado.listo => (const Color(0xFFDCF5EC), const Color(0xFF0E7A5F)),
      _TipoEstado.falta => (const Color(0xFFFFF1DB), const Color(0xFFB86E00)),
    };
    return Opacity(
      opacity: onTap == null ? .7 : 1,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Cuadrito(icono, color, tam: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        resumen,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: KipuColores.gris,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: fondo,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          estado.texto,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: texto,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  const KipuIcon(
                    KipuIcono.flecha,
                    size: 18,
                    color: Color(0xFFB5B2C4),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Ventanas ────────────────────────────────────────────────────────────────

/// "Configura tu año": año, periodos y escalas seguidos.
Future<void> configurarAnio(BuildContext context, ConfigAcademica c) async {
  var actual = c;
  final pasos = [editarAnio, editarPeriodos, editarEscalas];
  for (var i = 0; i < pasos.length; i++) {
    final r = await pasos[i](context, actual, paso: i + 1);
    if (r == null || !context.mounted) return;
    actual = r;
  }
  await db.guardarConfigAcademica(actual.copiar(configurado: true));
}

/// Subtítulo y texto del botón cuando la ventana es un paso del asistente.
String _sub(String normal, int? paso) =>
    paso == null ? normal : 'Paso $paso de 3';

String _boton(int? paso) => switch (paso) {
  null => 'Guardar',
  3 => 'Terminar',
  _ => 'Siguiente',
};

Future<ConfigAcademica?> editarAnio(
  BuildContext context,
  ConfigAcademica c, {
  int? paso,
}) {
  var inicio = c.inicio;
  var fin = c.fin;
  final feriados = paisPorCodigo(c.pais).feriadosDe(c.anio);
  Future<void> rango(
    BuildContext ctx,
    StateSetter setState,
    bool porFin,
  ) async {
    final r = await elegirRango(
      ctx,
      icono: KipuIcono.calendario,
      titulo: 'Año escolar ${c.anio}',
      anio: c.anio,
      inicio: inicio,
      fin: fin,
      empezarPorFin: porFin,
      feriados: feriados,
    );
    if (r != null) setState(() => (inicio, fin) = r);
  }

  return showDialog<ConfigAcademica>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Ventana(
        icono: KipuIcono.calendario,
        titulo: 'Año escolar ${c.anio}',
        subtitulo: _sub('Cuándo empiezan y terminan las clases', paso),
        contenido: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _CampoFecha(
                    'Inicio de clases',
                    inicio,
                    onTap: () => rango(ctx, setState, false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _CampoFecha(
                    'Fin de clases',
                    fin,
                    onTap: () => rango(ctx, setState, true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (inicio != null && fin != null)
              _Info(
                KipuIcono.horario,
                const Color(0xFF12A58C),
                _resumenAnio(inicio!, fin!, feriados, c.periodos),
              )
            else
              const _Info(
                KipuIcono.aviso,
                Color(0xFFF39C12),
                'Toca una fecha para elegir el inicio y el fin en el '
                'calendario; los feriados ya están marcados.',
              ),
            const SizedBox(height: 18),
            _BotonesVentana(
              texto: _boton(paso),
              onGuardar: () async {
                final nueva = c.copiar(inicio: inicio, fin: fin);
                await db.guardarConfigAcademica(nueva);
                if (ctx.mounted) Navigator.pop(ctx, nueva);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

Future<ConfigAcademica?> editarPeriodos(
  BuildContext context,
  ConfigAcademica c, {
  int? paso,
}) {
  var tipo = c.tipoPeriodo;
  var periodos = [...c.periodos];
  const tipos = ['bimestre', 'trimestre', 'semestre'];
  return showDialog<ConfigAcademica>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final actual = c
            .copiar(periodos: periodos)
            .periodoActual(DateTime.now());
        return Ventana(
          icono: KipuIcono.horario,
          titulo: paso == null ? 'Periodos' : '¿Cómo divides tu año?',
          subtitulo: _sub('Año escolar ${c.anio}', paso),
          contenido: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KipuSegmentos(
                const ['Bimestres', 'Trimestres', 'Semestres'],
                tipos.indexOf(tipo),
                (i) => setState(() {
                  if (tipos[i] == tipo) return;
                  tipo = tipos[i];
                  periodos = periodosDe(tipo);
                }),
              ),
              const SizedBox(height: 14),
              if (tipo != c.tipoPeriodo)
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: _Info(
                    KipuIcono.aviso,
                    Color(0xFFF39C12),
                    'Al cambiar de tipo las fechas se vacían. Las notas que '
                    'ya pusiste se quedan en su número de periodo.',
                  ),
                ),
              if (actual != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Info(
                    KipuIcono.check,
                    _coloresPeriodo[(actual - 1) % _coloresPeriodo.length],
                    'Estás en el ${periodos[actual - 1].nombre} · termina el '
                    '${_corta(periodos[actual - 1].fin!)}',
                  ),
                ),
              for (var i = 0; i < periodos.length; i++)
                _FilaPeriodo(
                  numero: i + 1,
                  periodo: periodos[i],
                  onElegir: (porFin) async {
                    final p = periodos[i];
                    final r = await elegirRango(
                      ctx,
                      icono: KipuIcono.horario,
                      titulo: p.nombre,
                      anio: c.anio,
                      inicio: p.inicio,
                      fin: p.fin,
                      empezarPorFin: porFin,
                      feriados: paisPorCodigo(c.pais).feriadosDe(c.anio),
                      otros: [
                        for (final o in periodos)
                          if (o != p && o.inicio != null && o.fin != null)
                            (o.inicio!, o.fin!),
                      ],
                    );
                    if (r != null) {
                      setState(
                        () => periodos[i] = p.copiar(inicio: r.$1, fin: r.$2),
                      );
                    }
                  },
                ),
              // Reparte el año escolar en partes parecidas cuando faltan
              // fechas; luego se ajusta cada una a mano (vacaciones).
              if (periodos.any((p) => p.inicio == null || p.fin == null))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _Accion(
                      KipuIcono.calendario,
                      const Color(0xFF4F5BD5),
                      c.inicio != null && c.fin != null
                          ? 'Repartir el año en ${periodos.length} '
                                '${_plural(tipo)}'
                          : 'Para repartir el año, pon antes sus fechas',
                      onTap: c.inicio == null || c.fin == null
                          ? null
                          : () => setState(() {
                              final partes = _repartir(
                                c.inicio!,
                                c.fin!,
                                periodos.length,
                              );
                              periodos = [
                                for (var i = 0; i < periodos.length; i++)
                                  periodos[i].copiar(
                                    inicio: partes[i].$1,
                                    fin: partes[i].$2,
                                  ),
                              ];
                            }),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              _BotonesVentana(
                texto: _boton(paso),
                onGuardar: () async {
                  final nueva = c.copiar(tipoPeriodo: tipo, periodos: periodos);
                  await db.guardarConfigAcademica(nueva);
                  if (ctx.mounted) Navigator.pop(ctx, nueva);
                },
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Días de clase (lunes a viernes sin feriados) entre dos fechas.
int _diasDeClase(String inicio, String fin, Map<String, String> feriados) {
  var d = DateTime.parse(inicio);
  final f = DateTime.parse(fin);
  var n = 0;
  while (!d.isAfter(f)) {
    if (d.weekday <= 5 && !feriados.containsKey(claveFecha(d))) n++;
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return n;
}

/// «40 semanas · 172 días de clase». Si los periodos tienen fechas, las
/// vacaciones entre ellos no cuentan.
String _resumenAnio(
  String inicio,
  String fin,
  Map<String, String> feriados,
  List<Periodo> periodos,
) {
  final dias = DateTime.parse(fin).difference(DateTime.parse(inicio)).inDays;
  final semanas = ((dias + 1) / 7).round();
  final completos = periodos.every((p) => p.inicio != null && p.fin != null);
  var clase = 0;
  if (completos) {
    for (final p in periodos) {
      final a = p.inicio!.compareTo(inicio) < 0 ? inicio : p.inicio!;
      final b = p.fin!.compareTo(fin) > 0 ? fin : p.fin!;
      if (a.compareTo(b) <= 0) clase += _diasDeClase(a, b, feriados);
    }
  } else {
    clase = _diasDeClase(inicio, fin, feriados);
  }
  return '$semanas semanas · $clase días de clase (lunes a viernes, sin '
      'feriados${completos ? ' ni vacaciones' : ''})';
}

/// Reparte el año escolar en [cuantos] periodos parecidos: cada uno empieza
/// en día de semana y termina en viernes; el último acaba con el año.
List<(String, String)> _repartir(String inicio, String fin, int cuantos) {
  final a = DateTime.parse(inicio);
  final b = DateTime.parse(fin);
  final total = b.difference(a).inDays + 1;
  DateTime dia(int n) => DateTime(a.year, a.month, a.day + n);
  final r = <(String, String)>[];
  var desde = a;
  for (var i = 0; i < cuantos; i++) {
    var hasta = i == cuantos - 1
        ? b
        : dia((total * (i + 1) / cuantos).round() - 1);
    // Termina en viernes si cae en fin de semana.
    while (i < cuantos - 1 && hasta.weekday > 5) {
      hasta = DateTime(hasta.year, hasta.month, hasta.day - 1);
    }
    r.add((claveFecha(desde), claveFecha(hasta)));
    desde = DateTime(hasta.year, hasta.month, hasta.day + 1);
    while (desde.weekday > 5) {
      desde = DateTime(desde.year, desde.month, desde.day + 1);
    }
  }
  return r;
}

/// Nota de un renglón con cuadrito de color y fondo suave del mismo color.
class _Info extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String texto;
  const _Info(this.icono, this.color, this.texto);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
    decoration: BoxDecoration(
      color: Color.lerp(color, Colors.white, .88),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Cuadrito(icono, color, tam: 30),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 13,
              color: Color.lerp(color, Colors.black, .45),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Botón de acción con fondo suave y cuadrito de color.
class _Accion extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String texto;
  final VoidCallback? onTap;
  const _Accion(this.icono, this.color, this.texto, {this.onTap});

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onTap == null ? .5 : 1,
    child: Material(
      color: Color.lerp(color, Colors.white, .88),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 9, 14, 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Cuadrito(icono, color, tam: 28),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  texto,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color.lerp(color, Colors.black, .3),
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

// Un color por periodo, como las pestañas.
const _coloresPeriodo = [
  Color(0xFF4F5BD5),
  Color(0xFF12A58C),
  Color(0xFFF39C12),
  Color(0xFFE5566B),
];

class _FilaPeriodo extends StatelessWidget {
  final int numero;
  final Periodo periodo;
  final ValueChanged<bool> onElegir; // true: empezar por el fin

  const _FilaPeriodo({
    required this.numero,
    required this.periodo,
    required this.onElegir,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7FB),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: degradadoSeccion(
                _coloresPeriodo[(numero - 1) % _coloresPeriodo.length],
              ),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              '$numero',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              periodo.nombre,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          _Fecha(periodo.inicio, 'Inicio', onTap: () => onElegir(false)),
          const SizedBox(width: 6),
          _Fecha(periodo.fin, 'Fin', onTap: () => onElegir(true)),
        ],
      ),
    );
  }
}

/// Píldora de fecha: muestra "9 mar" o, si falta, el texto en ámbar.
class _Fecha extends StatelessWidget {
  final String? valor;
  final String vacio;
  final VoidCallback onTap;

  const _Fecha(this.valor, this.vacio, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final falta = valor == null;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: falta ? const Color(0xFFFFF8EC) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: falta
                ? const Color(0xFFF3C98B)
                : KipuColores.morado.withValues(alpha: .3),
          ),
        ),
        child: Text(
          falta ? vacio : _corta(valor!),
          style: TextStyle(
            fontSize: 13,
            color: falta ? const Color(0xFFB86E00) : KipuColores.tinta,
          ),
        ),
      ),
    );
  }
}

class _CampoFecha extends StatelessWidget {
  final String etiqueta;
  final String? valor;
  final VoidCallback onTap;

  const _CampoFecha(this.etiqueta, this.valor, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: KipuColores.morado.withValues(alpha: .45),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    valor == null
                        ? 'Elegir fecha'
                        : DateFormat(
                            "d 'de' MMMM",
                            'es_PE',
                          ).format(DateTime.parse(valor!)),
                    style: TextStyle(
                      color: valor == null
                          ? KipuColores.gris
                          : KipuColores.tinta,
                    ),
                  ),
                ),
                KipuIcon(
                  KipuIcono.calendario,
                  size: 20,
                  color: KipuColores.morado,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Future<ConfigAcademica?> editarEscalas(
  BuildContext context,
  ConfigAcademica c, {
  int? paso,
}) {
  var escalas = [...c.escalas];
  var porDefecto = c.escalaPorDefecto;
  return showDialog<ConfigAcademica>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Ventana(
        icono: KipuIcono.estrella,
        titulo: 'Escalas de calificación',
        subtitulo: _sub('Toca una para usarla por defecto', paso),
        contenido: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, e) in escalas.indexed)
              _TarjetaEscala(
                e,
                color: _coloresEscala[i % _coloresEscala.length],
                elegida: e.id == porDefecto,
                onTap: () => setState(() => porDefecto = e.id),
                // Las que vienen con el país no se borran.
                onBorrar: e.id.startsWith('p_')
                    ? () => setState(() {
                        escalas.remove(e);
                        if (porDefecto == e.id) porDefecto = escalas.first.id;
                      })
                    : null,
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: _Accion(
                KipuIcono.agregar,
                ColorAccion.agregar,
                'Nueva escala',
                onTap: () async {
                  final nueva = await _nuevaEscala(ctx);
                  if (nueva != null) setState(() => escalas.add(nueva));
                },
              ),
            ),
            const SizedBox(height: 16),
            _BotonesVentana(
              texto: _boton(paso),
              onGuardar: () async {
                final nueva = c.copiar(
                  escalas: escalas,
                  escalaPorDefecto: porDefecto,
                );
                await db.guardarConfigAcademica(nueva);
                if (ctx.mounted) Navigator.pop(ctx, nueva);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

// Un color por escala, para distinguirlas de un vistazo.
const _coloresEscala = [
  Color(0xFFF5B400),
  Color(0xFF3B8FE0),
  Color(0xFF12A58C),
  Color(0xFF7B61FF),
  Color(0xFFE5566B),
];

class _TarjetaEscala extends StatelessWidget {
  final Escala escala;
  final Color color;
  final bool elegida;
  final VoidCallback onTap;
  final VoidCallback? onBorrar;

  const _TarjetaEscala(
    this.escala, {
    required this.color,
    required this.elegida,
    required this.onTap,
    this.onBorrar,
  });

  @override
  Widget build(BuildContext context) {
    final tinta = Color.lerp(color, Colors.black, .35)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          decoration: BoxDecoration(
            color: elegida
                ? Color.lerp(color, Colors.white, .9)
                : const Color(0xFFF7F7FB),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: elegida ? color : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Cuadrito(
                escala.numerica ? KipuIcono.numeral : KipuIcono.estrella,
                color,
                tam: 34,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            escala.nombre,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (elegida)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'POR DEFECTO',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          )
                        else
                          Text(
                            'Usar por defecto',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: tinta,
                            ),
                          ),
                        if (onBorrar != null) ...[
                          const SizedBox(width: 8),
                          Tooltip(
                            message: 'Borrar escala',
                            child: Material(
                              color: Color.lerp(
                                ColorAccion.borrar,
                                Colors.white,
                                .88,
                              ),
                              borderRadius: BorderRadius.circular(9),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(9),
                                onTap: onBorrar,
                                child: const SizedBox(
                                  width: 30,
                                  height: 30,
                                  child: Center(
                                    child: KipuIcon(
                                      KipuIcono.borrar,
                                      size: 16,
                                      color: ColorAccion.borrar,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    _Valores(escala),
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

/// Valores de una escala en píldoras de su color, y su nota aprobatoria.
class _Valores extends StatelessWidget {
  final Escala escala;
  const _Valores(this.escala);

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final v in escala.valores)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: Color(v.color).withValues(alpha: .12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            v.descripcion.isEmpty ? v.codigo : '${v.codigo} · ${v.descripcion}',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(v.color),
            ),
          ),
        ),
      if (escala.aprueba != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            'Aprueba con ${_numero(escala.aprueba!)}',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: KipuColores.gris,
            ),
          ),
        ),
    ],
  );
}

String _numero(double n) =>
    n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toString();

// Colores de los tramos de una escala nueva, del más alto al más bajo.
const _coloresTramos = [
  0xFF5B4BD6,
  0xFF2557C7,
  0xFF0E7A5F,
  0xFFB86E00,
  0xFFC2334A,
];

Future<Escala?> _nuevaEscala(BuildContext context) {
  final nombre = TextEditingController();
  final valores = TextEditingController();
  final minimo = TextEditingController(text: '0');
  final maximo = TextEditingController(text: '10');
  final aprueba = TextEditingController(text: '6');
  var numerica = false;
  final form = GlobalKey<FormState>();
  double? n(TextEditingController t) =>
      double.tryParse(t.text.trim().replaceAll(',', '.'));
  // La escala con lo escrito, o null si aún no está completa.
  Escala? armar() {
    final id = 'p_${DateTime.now().millisecondsSinceEpoch}';
    final titulo = nombre.text.trim().isEmpty ? 'Nueva' : nombre.text.trim();
    if (!numerica) {
      final partes = _partes(valores.text);
      if (partes.length < 2) return null;
      return Escala(
        id: id,
        nombre: titulo,
        valores: [
          for (var i = 0; i < partes.length; i++)
            ValorEscala(
              partes[i],
              '',
              _coloresTramos[(i *
                      (_coloresTramos.length - 1) ~/
                      (partes.length - 1))
                  .clamp(0, _coloresTramos.length - 1)],
            ),
        ],
      );
    }
    final (lo, hi, ap) = (n(minimo), n(maximo), n(aprueba));
    if (lo == null || hi == null || ap == null) return null;
    if (lo >= hi || ap <= lo || ap > hi) return null;
    return Escala(
      id: id,
      nombre: titulo,
      numerica: true,
      minimo: lo,
      maximo: hi,
      aprueba: ap,
      valores: [
        ValorEscala(
          '${_numero(ap)}–${_numero(hi)}',
          'Aprobado',
          _coloresTramos[1],
          desde: ap,
        ),
        ValorEscala(
          '${_numero(lo)}–${_numero(ap)}',
          'Desaprobado',
          _coloresTramos.last,
          desde: lo,
        ),
      ],
    );
  }

  return showDialog<Escala>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Ventana(
        icono: KipuIcono.estrella,
        titulo: 'Nueva escala',
        subtitulo: 'Letras, conceptos o números',
        contenido: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KipuSegmentos(
                const ['Letras o conceptos', 'Numérica'],
                numerica ? 1 : 0,
                (i) => setState(() => numerica = i == 1),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: nombre,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Nombre',
                  hintText: numerica ? 'Ej. Numérica 1 a 10' : 'Ej. Conceptos',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Escribe un nombre' : null,
              ),
              const SizedBox(height: 12),
              if (!numerica)
                TextFormField(
                  controller: valores,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Valores, del mejor al más bajo',
                    hintText: 'Ej. Excelente, Bueno, Regular, Malo',
                  ),
                  validator: (v) => _partes(v).length < 2
                      ? 'Escribe al menos 2 valores'
                      : null,
                )
              else
                Row(
                  children: [
                    for (final (etiqueta, ctrl) in [
                      ('Mínima', minimo),
                      ('Máxima', maximo),
                      ('Aprueba con', aprueba),
                    ]) ...[
                      Expanded(
                        child: TextFormField(
                          controller: ctrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(labelText: etiqueta),
                          onChanged: (_) => setState(() {}),
                          validator: (v) {
                            if (double.tryParse(
                                  (v ?? '').trim().replaceAll(',', '.'),
                                ) ==
                                null) {
                              return 'Número';
                            }
                            final (lo, hi, ap) = (
                              n(minimo),
                              n(maximo),
                              n(aprueba),
                            );
                            if (lo == null || hi == null || ap == null) {
                              return null;
                            }
                            if (ctrl == maximo && hi <= lo) {
                              return 'Mayor que la mínima';
                            }
                            if (ctrl == aprueba && (ap <= lo || ap > hi)) {
                              return 'Entre mín. y máx.';
                            }
                            return null;
                          },
                        ),
                      ),
                      if (etiqueta != 'Aprueba con') const SizedBox(width: 10),
                    ],
                  ],
                ),
              const SizedBox(height: 18),
              // Vista previa de cómo queda, mientras se escribe.
              if (armar() case final e?) ...[
                const SizedBox(height: 14),
                const Text(
                  'Así se verá',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: KipuColores.gris,
                  ),
                ),
                const SizedBox(height: 6),
                _Valores(e),
              ],
              const SizedBox(height: 18),
              _BotonesVentana(
                texto: 'Agregar',
                onGuardar: () {
                  if (!form.currentState!.validate()) return;
                  Navigator.pop(ctx, armar());
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

List<String> _partes(String? texto) => (texto ?? '')
    .split(',')
    .map((p) => p.trim())
    .where((p) => p.isNotEmpty)
    .toList();

class _BotonesVentana extends StatelessWidget {
  final String texto;
  final VoidCallback onGuardar;
  const _BotonesVentana({required this.texto, required this.onGuardar});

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

/// Decimales, redondeo y «mostrar letra» que traen las columnas nuevas del
/// registro, y la nota aprobatoria de cada escala numérica (solo lectura:
/// se cambia en la escala).
Future<void> editarPromedio(BuildContext context, ConfigAcademica c) async {
  var cfg = columnaPorDefecto(await db.leerAjuste(claveColumnaDefecto));
  if (!context.mounted) return;
  final numericas = [
    for (final e in c.escalas)
      if (e.numerica) e,
  ];
  Widget etiqueta(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 14, 0, 8),
    child: Text(
      t,
      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
    ),
  );
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Ventana(
        icono: KipuIcono.promedio,
        titulo: 'Promedio y redondeo',
        subtitulo: 'Para las columnas nuevas del registro',
        contenido: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Así saldrán las notas numéricas y los promedios de las '
              'columnas que crees desde ahora. Cada columna lo puede cambiar '
              'en «Más opciones».',
              style: TextStyle(fontSize: 13, color: KipuColores.gris),
            ),
            etiqueta('Decimales'),
            KipuSegmentos(
              const ['Sin decimales', '1 decimal', '2 decimales'],
              cfg.decimales,
              (d) => setState(() => cfg = cfg.copiar(decimales: d)),
            ),
            etiqueta('Redondeo'),
            KipuSegmentos(
              [for (final r in Redondeo.values) r.nombre],
              cfg.redondeo.index,
              (i) => setState(
                () => cfg = cfg.copiar(redondeo: Redondeo.values[i]),
              ),
            ),
            const SizedBox(height: 10),
            _Info(
              KipuIcono.calculadora,
              const Color(0xFF3B8FE0),
              'Ejemplo: ${ejemploRedondeo(cfg.decimales, cfg.redondeo)}',
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: cfg.mostrarLetra,
              onChanged: (v) =>
                  setState(() => cfg = cfg.copiar(mostrarLetra: v)),
              title: const Text(
                'Mostrar también la letra',
                style: TextStyle(fontSize: 14.5),
              ),
              subtitle: const Text(
                'En notas numéricas: «16 · A»',
                style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
              ),
            ),
            if (numericas.isNotEmpty) ...[
              etiqueta('Nota aprobatoria'),
              for (final (i, e) in numericas.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Cuadrito(
                        KipuIcono.numeral,
                        _coloresEscala[(i + 1) % _coloresEscala.length],
                        tam: 26,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${e.nombre}: '
                          '${e.aprueba == null ? 'sin nota aprobatoria' : 'aprueba con ${_numero(e.aprueba!)}'}',
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: _Accion(
                  KipuIcono.estrella,
                  const Color(0xFFF5B400),
                  'Otra nota aprobatoria: nueva escala',
                  onTap: () async {
                    // Guarda lo elegido aquí y abre las escalas.
                    await db.guardarAjuste(claveColumnaDefecto, cfg.aTexto());
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    if (context.mounted) await editarEscalas(context, c);
                  },
                ),
              ),
            ],
            const SizedBox(height: 18),
            _BotonesVentana(
              texto: 'Guardar',
              onGuardar: () async {
                await db.guardarAjuste(claveColumnaDefecto, cfg.aTexto());
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    ),
  );
}
