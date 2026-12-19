import 'package:flutter_test/flutter_test.dart';
import 'package:kipu/data/frases.dart';

void main() {
  test('el jueves anima porque falta un día', () {
    final jueves = [
      for (var d = 0; d < 28; d += 7) DateTime(2026, 12, 17 + d, 10),
    ];
    expect(jueves.map(fraseDelDia).toSet().length, greaterThan(1));
    expect(fraseDelDia(DateTime(2026, 12, 17, 10)), isNotEmpty);
  });

  test('cambia según la hora y el fin de semana', () {
    expect(
      fraseDelDia(DateTime(2026, 12, 18, 19)),
      isNot(fraseDelDia(DateTime(2026, 12, 18, 9))),
    );
    expect(saludoDeHora(DateTime(2026, 12, 18, 8)), 'Buenos días');
    expect(saludoDeHora(DateTime(2026, 12, 18, 15)), 'Buenas tardes');
    expect(saludoDeHora(DateTime(2026, 12, 18, 21)), 'Buenas noches');
  });

  test('el mismo día da la misma frase', () {
    expect(
      fraseDelDia(DateTime(2026, 12, 16, 8)),
      fraseDelDia(DateTime(2026, 12, 16, 11)),
    );
  });
}
