import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme.dart';
import 'cuadrito.dart';
import 'kipu_icono.dart';
import 'ventana.dart';

/// Año que se guarda cuando el docente no quiere dar su año de nacimiento
/// (bisiesto, para que el 29 de febrero sea válido). Solo importan día y mes.
const anioSinDar = 1904;

/// «18 de diciembre» o «18 de diciembre de 1990».
String textoCumple(DateTime d) => d.year == anioSinDar
    ? DateFormat("d 'de' MMMM", 'es').format(d)
    : DateFormat("d 'de' MMMM 'de' y", 'es').format(d);

/// Ventana para elegir el cumpleaños: día y mes, y el año si quiere.
/// Devuelve null si se cancela.
Future<DateTime?> elegirCumple(BuildContext context, DateTime? inicial) =>
    ventanaCentrada<DateTime>(
      context: context,
      ancho: 420,
      builder: (ctx) => _ElegirCumple(inicial: inicial),
    );

class _ElegirCumple extends StatefulWidget {
  final DateTime? inicial;
  const _ElegirCumple({this.inicial});

  @override
  State<_ElegirCumple> createState() => _ElegirCumpleState();
}

class _ElegirCumpleState extends State<_ElegirCumple> {
  late int _mes = widget.inicial?.month ?? DateTime.now().month;
  late int _dia = widget.inicial?.day ?? DateTime.now().day;
  late int? _anio = widget.inicial == null || widget.inicial!.year == anioSinDar
      ? null
      : widget.inicial!.year;

  int get _diasDelMes => DateTime(_anio ?? anioSinDar, _mes + 1, 0).day;

  @override
  Widget build(BuildContext context) {
    final dias = _diasDelMes;
    if (_dia > dias) _dia = dias;
    final meses = [
      for (var m = 1; m <= 12; m++)
        DateFormat('MMMM', 'es').format(DateTime(2000, m)),
    ];
    final hoy = DateTime.now().year;
    final elegido = DateTime(_anio ?? anioSinDar, _mes, _dia);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Cuadrito(KipuIcono.cumple, const Color(0xFFFF3B7F), tam: 42),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Tu cumpleaños',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Kipu te saludará ese día. El año es opcional.',
            style: TextStyle(color: KipuColores.gris, fontSize: 13),
          ),
          const SizedBox(height: 18),
          const _Etiqueta('Mes'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var m = 1; m <= 12; m++)
                _Chip(
                  meses[m - 1].substring(0, 3),
                  activo: m == _mes,
                  onTap: () => setState(() => _mes = m),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const _Etiqueta('Día'),
          GridView.count(
            crossAxisCount: 7,
            childAspectRatio: 1.45,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            children: [
              for (var d = 1; d <= dias; d++)
                _Dia(
                  d,
                  activo: d == _dia,
                  onTap: () => setState(() => _dia = d),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const _Etiqueta('Año (opcional)'),
          DropdownButtonFormField<int?>(
            initialValue: _anio,
            isExpanded: true,
            decoration: const InputDecoration(isDense: true),
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('Prefiero no decirlo'),
              ),
              for (var a = hoy - 18; a >= 1940; a--)
                DropdownMenuItem(value: a, child: Text('$a')),
            ],
            onChanged: (a) => setState(() => _anio = a),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFEEF4),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const KipuIcon(
                  KipuIcono.cumple,
                  size: 18,
                  color: Color(0xFFC2185B),
                ),
                const SizedBox(width: 8),
                Text(
                  textoCumple(elegido),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFC2185B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, elegido),
                  child: const Text('Listo'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  final String texto;
  const _Etiqueta(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      texto.toUpperCase(),
      style: const TextStyle(
        fontSize: 11.5,
        letterSpacing: .6,
        fontWeight: FontWeight.w600,
        color: KipuColores.gris,
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  final String texto;
  final bool activo;
  final VoidCallback onTap;
  const _Chip(this.texto, {required this.activo, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: activo ? KipuColores.morado : const Color(0xFFF3F3F8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '${texto[0].toUpperCase()}${texto.substring(1)}',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: activo ? Colors.white : KipuColores.tinta,
        ),
      ),
    ),
  );
}

class _Dia extends StatelessWidget {
  final int dia;
  final bool activo;
  final VoidCallback onTap;
  const _Dia(this.dia, {required this.activo, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    customBorder: const CircleBorder(),
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: activo ? KipuColores.morado : Colors.transparent,
      ),
      child: Text(
        '$dia',
        style: TextStyle(
          fontSize: 14,
          fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
          color: activo ? Colors.white : KipuColores.tinta,
        ),
      ),
    ),
  );
}
