import 'package:flutter/material.dart';

import '../data/pasar_anio.dart';
import '../data/registro.dart' show tituloNombre;
import '../main.dart';
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/selector_color.dart';
import '../widgets/ventana.dart';

/// Color de todo lo del cambio de año.
const _tono = Color(0xFF0E7C86);

/// Ventana «Pasar al año 2027»: qué hace cada salón y quiénes pasan.
Future<void> pasarAlAnio(
  BuildContext context, {
  required int desde,
  required int hacia,
}) async {
  final secciones = await db.seccionesDe(desde);
  if (!context.mounted) return;
  final avisos = ScaffoldMessenger.of(context);
  final r = await showDialog<ResultadoAnio>(
    context: context,
    barrierColor: KipuColores.tinta.withValues(alpha: .45),
    builder: (_) =>
        _PasarAnio(secciones: secciones, desde: desde, hacia: hacia),
  );
  if (r == null) return;
  final n = r.cursos.length, e = r.estudiantes;
  avisos
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 10),
        persist: false,
        // Encima del botón «Editar», para que «Deshacer» se pueda tocar.
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 88),
        content: Text(
          [
            'Año $hacia listo:',
            n == 1 ? '1 curso' : '$n cursos',
            if (e > 0) 'y ${e == 1 ? '1 estudiante' : '$e estudiantes'}',
          ].join(' '),
        ),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () => db.deshacerAnio(r),
        ),
      ),
    );
}

/// Año que se está viendo en Mis cursos, con los demás y el que sigue.
class BotonAnio extends StatelessWidget {
  final int activo;
  final List<int> anios;
  const BotonAnio({super.key, required this.activo, required this.anios});

  @override
  Widget build(BuildContext context) {
    final lista = {...anios, activo}.toList()..sort((a, b) => b - a);
    final nuevo = (anios.firstOrNull ?? activo) + 1;
    return PopupMenuButton<int>(
      tooltip: 'Año escolar',
      color: Colors.white,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (a) => a == -1
          ? pasarAlAnio(context, desde: anios.first, hacia: nuevo)
          : db.guardarAjuste('anio_activo', '$a'),
      itemBuilder: (_) => [
        for (final a in lista)
          PopupMenuItem(
            value: a,
            child: Row(
              children: [
                Cuadrito(
                  KipuIcono.calendario,
                  a == lista.first ? _tono : KipuColores.gris,
                  tam: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Año $a',
                    style: TextStyle(
                      fontWeight: a == activo
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
                if (a == activo)
                  KipuIcon(
                    KipuIcono.check,
                    size: 18,
                    color: KipuColores.morado,
                  ),
              ],
            ),
          ),
        if (anios.isNotEmpty) ...[
          const PopupMenuDivider(),
          PopupMenuItem(
            value: -1,
            child: Row(
              children: [
                const Cuadrito(KipuIcono.arriba, ColorAccion.agregar, tam: 28),
                const SizedBox(width: 12),
                Text('Pasar al año $nuevo'),
              ],
            ),
          ),
        ],
      ],
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Color.lerp(_tono, Colors.white, .88),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const KipuIcon(KipuIcono.calendario, size: 18, color: _tono),
            const SizedBox(width: 6),
            Text(
              '$activo',
              style: const TextStyle(color: _tono, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso en Mis cursos: estás viendo un año anterior, el año no tiene cursos
/// o ya toca pasar al siguiente. Vacío si no hay nada que decir.
class AvisoAnio extends StatelessWidget {
  final int activo;
  final List<int> anios;

  /// Año del aviso que el docente cerró con la ✕.
  final String? cerrado;
  const AvisoAnio({
    super.key,
    required this.activo,
    required this.anios,
    required this.cerrado,
  });

  @override
  Widget build(BuildContext context) {
    final antes = anios.where((a) => a < activo).firstOrNull;
    final hoy = DateTime.now();
    final String titulo, detalle, boton;
    final VoidCallback onTap;
    VoidCallback? onCerrar;
    if (anios.isNotEmpty && activo < anios.first) {
      titulo = 'Estás viendo el año $activo';
      detalle = 'Sus notas y estudiantes siguen guardados.';
      boton = 'Ir a ${anios.first}';
      onTap = () => db.guardarAjuste('anio_activo', '${anios.first}');
    } else if (!anios.contains(activo) && antes != null) {
      titulo = 'El año $activo aún no tiene cursos';
      detalle = 'Trae los de $antes con sus estudiantes.';
      boton = 'Traer cursos';
      onTap = () => pasarAlAnio(context, desde: antes, hacia: activo);
    } else if (anios.contains(activo) &&
        !hoy.isBefore(DateTime(activo, 12)) &&
        cerrado != '${activo + 1}') {
      titulo = '¿Listo para el año ${activo + 1}?';
      detalle = 'Pasa tus cursos y estudiantes sin escribirlos otra vez.';
      boton = 'Pasar al año ${activo + 1}';
      onTap = () => pasarAlAnio(context, desde: activo, hacia: activo + 1);
      onCerrar = () => db.guardarAjuste('aviso_anio_cerrado', '${activo + 1}');
    } else {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, caja) {
        final enFila = caja.maxWidth >= 560;
        final accion = FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _tono),
          onPressed: onTap,
          child: Text(boton),
        );
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            color: Color.lerp(_tono, Colors.white, .88),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Cuadrito(KipuIcono.calendario, _tono, tam: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          detalle,
                          style: const TextStyle(
                            fontSize: 13,
                            color: KipuColores.gris,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (enFila) ...[const SizedBox(width: 12), accion],
                  if (onCerrar != null)
                    IconButton(
                      tooltip: 'Ahora no',
                      onPressed: onCerrar,
                      icon: const KipuIcon(
                        KipuIcono.cerrar,
                        size: 16,
                        color: KipuColores.gris,
                      ),
                    ),
                ],
              ),
              if (!enFila) ...[const SizedBox(height: 10), accion],
            ],
          ),
        );
      },
    );
  }
}

class _PasarAnio extends StatefulWidget {
  final List<SeccionAnio> secciones;
  final int desde;
  final int hacia;
  const _PasarAnio({
    required this.secciones,
    required this.desde,
    required this.hacia,
  });

  @override
  State<_PasarAnio> createState() => _PasarAnioState();
}

class _PasarAnioState extends State<_PasarAnio> {
  late final List<PlanSeccion> _planes = [
    for (final s in widget.secciones) PlanSeccion(s.sugerido, s.seccion),
  ];
  bool _ocupado = false;
  String? _error;

  List<(SeccionAnio, PlanSeccion)> get _todo => [
    for (final (i, s) in widget.secciones.indexed) (s, _planes[i]),
  ];

  void _cambiar(int i, PlanSeccion p) => setState(() {
    _planes[i] = p;
    _error = null;
  });

  Future<void> _guardar() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final r = await db.pasarDeAnio(
        desde: widget.desde,
        hacia: widget.hacia,
        planes: _todo,
      );
      if (mounted) Navigator.pop(context, r);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _error =
            'No se pudo pasar de año. No se cambió nada; inténtalo otra '
            'vez.';
      });
    }
  }

  Future<void> _elegirEstudiantes(int i) async {
    final r = await showDialog<Set<String>>(
      context: context,
      builder: (_) => _QuienesPasan(
        seccion: widget.secciones[i],
        sinPasar: _planes[i].sinPasar,
      ),
    );
    if (r != null) _cambiar(i, _planes[i].copiar(sinPasar: r));
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final repetidos = cursosRepetidos(_todo);
    var cursos = 0;
    for (final (s, p) in _todo) {
      if (p.paso != Paso.no) cursos += s.cursos.length;
    }
    int? colegio;
    return Ventana(
      icono: KipuIcono.calendario,
      titulo: 'Pasar al año ${w.hacia}',
      subtitulo: 'Lo de ${w.desde} queda guardado',
      contenido: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Elige qué pasa con cada salón. Los cursos nuevos empiezan sin '
            'notas, y el horario se arma otra vez.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.35,
              color: KipuColores.gris,
            ),
          ),
          const SizedBox(height: 12),
          for (final (i, s) in w.secciones.indexed) ...[
            if (colegio != (colegio = s.colegio.id))
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: Text(
                  s.colegio.nombre,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            _TarjetaSeccion(
              seccion: s,
              plan: _planes[i],
              onCambio: (p) => _cambiar(i, p),
              onEstudiantes: () => _elegirEstudiantes(i),
            ),
          ],
          if (repetidos.isNotEmpty)
            AvisoError(
              'Se repite ${repetidos.join(', ')}. Cambia la sección o elige '
              '«No pasar» en uno.',
            )
          else if (_error != null)
            AvisoError(_error!),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: cursos == 0 || repetidos.isNotEmpty || _ocupado
                      ? null
                      : _guardar,
                  child: Text(
                    cursos == 1 ? 'Crear 1 curso' : 'Crear $cursos cursos',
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

class _TarjetaSeccion extends StatelessWidget {
  final SeccionAnio seccion;
  final PlanSeccion plan;
  final ValueChanged<PlanSeccion> onCambio;
  final VoidCallback onEstudiantes;
  const _TarjetaSeccion({
    required this.seccion,
    required this.plan,
    required this.onCambio,
    required this.onEstudiantes,
  });

  @override
  Widget build(BuildContext context) {
    final s = seccion;
    final sigue = s.gradoSiguiente;
    final opciones = [
      if (sigue != null) (Paso.suben, 'Suben a ${sigue.split(' ').first}'),
      (Paso.listaNueva, 'Lista nueva'),
      (Paso.no, 'No pasar'),
    ];
    final pasa = plan.paso != Paso.no;
    final total = s.estudiantes.length;
    final van = total - plan.sinPasar.length;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4E6F2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${s.grado} ${s.seccion} · ${s.nivel}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          Text(
            s.cursos.map((c) => c.nombre).join(', '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: KipuColores.gris),
          ),
          const SizedBox(height: 10),
          KipuSegmentos(
            [for (final o in opciones) o.$2],
            opciones.indexWhere((o) => o.$1 == plan.paso),
            (i) => onCambio(plan.copiar(paso: opciones[i].$1)),
          ),
          if (pasa) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    plan.paso == Paso.suben
                        ? 'Será $sigue'
                        : 'Será ${s.grado}, sin estudiantes',
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Cambiar la sección',
                  color: Colors.white,
                  onSelected: (v) => onCambio(plan.copiar(seccion: v)),
                  itemBuilder: (_) => [
                    for (final x in {
                      s.seccion,
                      ...['A', 'B', 'C', 'D', 'E', 'F', 'G', 'Única'],
                    })
                      PopupMenuItem(value: x, child: Text('Sección $x')),
                  ],
                  child: _Pastilla('Sección ${plan.seccion}', KipuIcono.abajo),
                ),
              ],
            ),
            if (plan.paso == Paso.suben && total > 0) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: onEstudiantes,
                  child: _Pastilla(
                    van == total
                        ? 'Pasan los $total estudiantes'
                        : 'Pasan $van de $total estudiantes',
                    KipuIcono.editar,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Pastilla extends StatelessWidget {
  final String texto;
  final KipuIcono icono;
  const _Pastilla(this.texto, this.icono);

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 40),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: Color.lerp(_tono, Colors.white, .88),
      borderRadius: BorderRadius.circular(11),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          texto,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: _tono,
          ),
        ),
        const SizedBox(width: 6),
        KipuIcon(icono, size: 15, color: _tono),
      ],
    ),
  );
}

/// Lista para desmarcar a quien repite o se cambia de colegio.
class _QuienesPasan extends StatefulWidget {
  final SeccionAnio seccion;
  final Set<String> sinPasar;
  const _QuienesPasan({required this.seccion, required this.sinPasar});

  @override
  State<_QuienesPasan> createState() => _QuienesPasanState();
}

class _QuienesPasanState extends State<_QuienesPasan> {
  late final _fuera = {...widget.sinPasar};

  @override
  Widget build(BuildContext context) {
    final l = widget.seccion.estudiantes;
    return DialogoKipu(
      icono: KipuIcono.estudiantes,
      color: _tono,
      ancho: 460,
      titulo: '¿Quiénes pasan?',
      subtitulo: 'Desmarca a quien repite o se va del colegio',
      contenido: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final e in l)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: _tono,
              value: !_fuera.contains(claveEstudiante(e)),
              title: Text(
                '${tituloNombre(e.apellidos)}, ${tituloNombre(e.nombres)}',
                style: const TextStyle(fontSize: 14.5),
              ),
              onChanged: (v) => setState(() {
                final k = claveEstudiante(e);
                v! ? _fuera.remove(k) : _fuera.add(k);
              }),
            ),
        ],
      ),
      acciones: [
        FilledButton(
          onPressed: () => Navigator.pop(context, _fuera),
          child: Text('Pasan ${l.length - _fuera.length}'),
        ),
      ],
    );
  }
}
