import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/database.dart';
import '../data/diario_db.dart' show colorTipoEvento, nombreTipoEvento;
import '../theme.dart';
import 'cuadrito.dart';
import 'kipu_icono.dart';

/// Fondo gris de la ventana; los grupos van en blanco encima (Telegram).
const fondoParaHoy = Color(0xFFF1F2F7);

/// Ícono de cada tipo de evento de la agenda.
KipuIcono iconoTipoEvento(String tipo) => switch (tipo) {
  'cumple' => KipuIcono.cumple,
  'reunion' => KipuIcono.charla,
  'entrega' => KipuIcono.notas,
  'examen' => KipuIcono.diana,
  'actividad' => KipuIcono.colegio,
  'feriado' => KipuIcono.calendario,
  'tarea' => KipuIcono.check,
  _ => KipuIcono.chincheta,
};

/// Ventana de la campanita: cumpleaños y agenda de hoy, en grupos blancos
/// como en Telegram. [ahora] permite fijar la hora en las capturas.
class PanelParaHoy extends StatelessWidget {
  final List<Evento> eventos;
  final DateTime ahora;
  final VoidCallback? onCalendario;
  final VoidCallback? onCerrar;

  const PanelParaHoy({
    super.key,
    required this.eventos,
    required this.ahora,
    this.onCalendario,
    this.onCerrar,
  });

  static DateTime? _horaDe(Evento e, DateTime dia) {
    if (e.hora == null) return null;
    final p = e.hora!.split(':');
    return DateTime(
      dia.year,
      dia.month,
      dia.day,
      int.parse(p[0]),
      int.parse(p[1]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cumples = eventos.where((e) => e.tipo == 'cumple').toList();
    final agenda = eventos.where((e) => e.tipo != 'cumple').toList()
      ..sort((a, b) => (a.hora ?? '').compareTo(b.hora ?? ''));
    // El próximo evento con hora que aún no pasa se resalta.
    final proximo = agenda
        .where((e) => _horaDe(e, ahora)?.isAfter(ahora) ?? false)
        .firstOrNull;
    final fecha = DateFormat("EEEE d 'de' MMMM", 'es').format(ahora);
    final total = eventos.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Cuadrito(KipuIcono.campana, const Color(0xFFFF4D5E), tam: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Para hoy',
                      style: TextStyle(
                        fontSize: 20,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: KipuColores.tinta,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${fecha[0].toUpperCase()}${fecha.substring(1)}'
                      '${total == 0 ? '' : ' · $total ${total == 1 ? 'aviso' : 'avisos'}'}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: KipuColores.gris,
                      ),
                    ),
                  ],
                ),
              ),
              if (onCerrar != null)
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: onCerrar,
                  icon: const KipuIcon(
                    KipuIcono.cerrar,
                    size: 20,
                    color: KipuColores.gris,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (eventos.isEmpty)
            const _Vacio()
          else ...[
            if (cumples.isNotEmpty) ...[
              _Titulo('Cumpleaños', cumples.length),
              _Grupo([
                for (final e in cumples)
                  _Fila(
                    evento: e,
                    derecha: const _Pastilla(
                      'Hoy',
                      Color(0xFFE5508E),
                      fuerte: true,
                    ),
                  ),
              ]),
              const SizedBox(height: 14),
            ],
            if (agenda.isNotEmpty) ...[
              _Titulo('Agenda', agenda.length),
              _Grupo([for (final e in agenda) _filaAgenda(e, e == proximo)]),
            ],
          ],
          if (onCalendario != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: onCalendario,
                icon: KipuIcon(
                  KipuIcono.calendario,
                  size: 18,
                  color: KipuColores.morado,
                ),
                label: const Text('Abrir Mi calendario'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _filaAgenda(Evento e, bool esProximo) {
    final color = Color(colorTipoEvento(e.tipo));
    final h = _horaDe(e, ahora);
    if (h == null) {
      return _Fila(evento: e, derecha: _Pastilla('Todo el día', color));
    }
    final texto = DateFormat('h:mm a', 'en_US').format(h).toLowerCase();
    final paso = h.isBefore(ahora);
    if (esProximo) {
      final min = h.difference(ahora).inMinutes;
      final falta = min < 60
          ? 'En $min min'
          : min < 180
          ? 'En ${(min / 60).floor()} h'
          : null;
      return _Fila(
        evento: e,
        resaltado: color,
        derecha: falta == null
            ? _Pastilla(texto, color, fuerte: true)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _Pastilla(falta, color, fuerte: true),
                  const SizedBox(height: 3),
                  Text(
                    texto,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ],
              ),
      );
    }
    return _Fila(
      evento: e,
      apagado: paso,
      derecha: _Pastilla(texto, paso ? KipuColores.gris : color),
    );
  }
}

class _Titulo extends StatelessWidget {
  final String texto;
  final int cuantos;
  const _Titulo(this.texto, this.cuantos);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 6, bottom: 6),
    child: Text(
      '${texto.toUpperCase()} · $cuantos',
      style: const TextStyle(
        fontSize: 11.5,
        letterSpacing: .6,
        fontWeight: FontWeight.w600,
        color: KipuColores.gris,
      ),
    ),
  );
}

class _Grupo extends StatelessWidget {
  final List<Widget> filas;
  const _Grupo(this.filas);

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < filas.length; i++) ...[
          if (i > 0)
            const Divider(
              height: 1,
              thickness: 1,
              indent: 62,
              color: Color(0xFFE7E7EF),
            ),
          filas[i],
        ],
      ],
    ),
  );
}

class _Fila extends StatelessWidget {
  final Evento evento;
  final Widget derecha;
  final bool apagado;
  final Color? resaltado;

  const _Fila({
    required this.evento,
    required this.derecha,
    this.apagado = false,
    this.resaltado,
  });

  @override
  Widget build(BuildContext context) {
    final color = Color(colorTipoEvento(evento.tipo));
    final sub = [
      if (evento.tipo != 'cumple') nombreTipoEvento(evento.tipo),
      if (evento.etiqueta != null) evento.etiqueta!,
    ].join(' · ');
    return Opacity(
      opacity: apagado ? .5 : 1,
      child: Container(
        color: resaltado?.withValues(alpha: .08),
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
                    evento.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: KipuColores.tinta,
                    ),
                  ),
                  if (sub.isNotEmpty) ...[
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
                ],
              ),
            ),
            const SizedBox(width: 10),
            derecha,
          ],
        ),
      ),
    );
  }
}

class _Pastilla extends StatelessWidget {
  final String texto;
  final Color color;
  final bool fuerte;
  const _Pastilla(this.texto, this.color, {this.fuerte = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: fuerte ? color : color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: fuerte ? Colors.white : color,
      ),
    ),
  );
}

class _Vacio extends StatelessWidget {
  const _Vacio();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        Cuadrito(KipuIcono.check, const Color(0xFF12C27E), tam: 52),
        const SizedBox(height: 12),
        const Text(
          'Nada pendiente para hoy',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: KipuColores.tinta,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Aquí verás los cumpleaños y lo que tengas en tu calendario.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: KipuColores.gris),
        ),
      ],
    ),
  );
}
