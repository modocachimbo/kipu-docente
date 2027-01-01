// El texto del dictado: signos dichos en voz alta, mayúsculas y cómo entra
// en lo que ya estaba escrito.

// Después de estas palabras «punto» es parte de la frase: «un punto menos».
const _antesDePunto =
    'un|el|al|del|ese|este|aquel|cada|otro|ningún|algún|primer|segundo|tercer|'
    'mismo|a|en|de|su|buen|cero|uno|dos|tres|cuatro|cinco|seis|siete|ocho|'
    'nueve|diez|once|doce|1';

// Y aquí «coma» es del verbo comer: «pedir que coma su lonchera».
const _antesDeComa = 'que|no|se|lo|la|le|una|en|de|ni';

RegExp _dicho(String palabras, [String antes = '']) => RegExp(
  '${antes.isEmpty ? '' : '(?<!(?:^|\\s)(?:$antes))'}'
  '(?<=\\S)\\s+(?:$palabras)(?=\\s|\$)',
  caseSensitive: false,
  unicode: true,
);

final _aparte = _dicho('punto\\s+(?:y\\s+)?aparte');
final _seguido = _dicho('punto\\s+(?:y\\s+)?seguido');
final _puntoComa = _dicho('punto\\s+y\\s+coma');
final _punto = _dicho(
  'punto(?!\\s+(?:de\\s+vista|decimal|\\d))',
  _antesDePunto,
);
final _coma = _dicho('coma', _antesDeComa);

/// Cambia «coma», «punto», «punto y coma» y «punto aparte» por su signo y
/// pone mayúscula después de cada punto.
String ponerSignos(String dicho, {bool mayuscula = true}) {
  var t = dicho
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(_aparte, '.\n')
      .replaceAll(_seguido, '.')
      .replaceAll(_puntoComa, ';')
      .replaceAll(_punto, '.')
      .replaceAll(_coma, ',')
      .replaceAll(RegExp(r'\n '), '\n')
      // Si el celular ya puso el signo, no se repite.
      .replaceAllMapped(RegExp(r'([.,;])[.,;]+'), (m) => m[1]!);
  t = t.replaceAllMapped(
    RegExp(r'([.!?]\s+)(\p{Ll})', unicode: true),
    (m) => '${m[1]}${m[2]!.toUpperCase()}',
  );
  if (mayuscula && t.isNotEmpty) t = t[0].toUpperCase() + t.substring(1);
  return t;
}

/// Lo dictado entre lo que había [antes] y [despues] del cursor.
/// Devuelve el texto y dónde queda el cursor.
(String, int) unirDictado(String antes, String dicho, String despues) {
  final a = antes.trimRight();
  final t = ponerSignos(
    dicho,
    mayuscula:
        a.isEmpty || RegExp(r'[.!?]$').hasMatch(a) || antes.endsWith('\n'),
  );
  if (t.isEmpty) return ('$antes$despues', antes.length);
  final junto = antes.isEmpty || RegExp(r'\s$').hasMatch(antes);
  final inicio = '$antes${junto ? '' : ' '}$t';
  final pegado = despues.isEmpty || RegExp(r'^[\s.,;:!?)]').hasMatch(despues);
  return ('$inicio${pegado ? '' : ' '}$despues', inicio.length);
}
