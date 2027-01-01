import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Íconos propios de Kipu, en estilo bicolor: trazo en el color principal y
/// relleno suave en el mismo color con transparencia.
enum KipuIcono {
  inicio,
  cursos,
  horario,
  asistencia,
  notas,
  reportes,
  diario,
  planificacion,
  copia,
  colegio,
  secciones,
  estudiantes,
  campana,
  buscar,
  calendario,
  mas,
  ubicacion,
  editar,
  estrella,
  cumple,
  ayuda,
  salir,
  ajustes,
  cerrar,
  check,
  abajo,
  arriba,
  flecha,
  agregar,
  borrar,
  ordenar,
  aviso,
  paleta,
  engranaje,
  diana,
  promedio,
  menu,
  sonrisa,
  equipo,
  calculadora,
  columna,
  chincheta,
  camara,
  microfono,
  pegar,
  participa,
  corazon,
  mochila,
  charla,
  celular,
  libro,
  deshacer,
  izquierda,
  derecha,
  obras,
  whatsapp,
  llamar,
  llave,
  candado,
  correo,
  ojo,
  ojoCerrado,
  refrescar,
  numeral,
  ficha,
  apuntes,
  familia,
  enviar,
  copiar,
  dado,
  descargar,
  rubrica,
  cotejo,
  escalaValoracion,
  examen,
  carpeta,
}

// R = relleno suave, T = trazo. Ambos se reemplazan por el color al dibujar.
const _svg = <KipuIcono, String>{
  KipuIcono.inicio: '''
<rect x="3" y="3" width="8" height="10" rx="2.5" fill="R"/>
<rect x="13" y="11" width="8" height="10" rx="2.5" fill="R"/>
<rect x="3" y="3" width="8" height="10" rx="2.5" stroke="T"/>
<rect x="13" y="3" width="8" height="6" rx="2.5" stroke="T"/>
<rect x="3" y="15" width="8" height="6" rx="2.5" stroke="T"/>
<rect x="13" y="11" width="8" height="10" rx="2.5" stroke="T"/>''',
  KipuIcono.cursos: '''
<path d="M3 5.5C3 4.7 3.7 4 4.5 4H9c1.7 0 3 1.3 3 3v13c0-1.1-.9-2-2-2H4.5c-.8 0-1.5-.7-1.5-1.5v-11Z" fill="R"/>
<path d="M3 5.5C3 4.7 3.7 4 4.5 4H9c1.7 0 3 1.3 3 3v13c0-1.1-.9-2-2-2H4.5c-.8 0-1.5-.7-1.5-1.5v-11Z" stroke="T"/>
<path d="M21 5.5c0-.8-.7-1.5-1.5-1.5H15c-1.7 0-3 1.3-3 3v13c0-1.1.9-2 2-2h5.5c.8 0 1.5-.7 1.5-1.5v-11Z" stroke="T"/>
<path d="M15 8h3M15 11h3" stroke="T"/>''',
  KipuIcono.horario: '''
<circle cx="12" cy="12" r="9" fill="R"/>
<circle cx="12" cy="12" r="9" stroke="T"/>
<path d="M12 7v5l3.5 2" stroke="T"/>''',
  KipuIcono.asistencia: '''
<rect x="4" y="3" width="16" height="18" rx="3" fill="R"/>
<rect x="4" y="3" width="16" height="18" rx="3" stroke="T"/>
<path d="m8 8.5 1.5 1.5L12 7.5M8 15l1.5 1.5L12 14M14.5 9h2M14.5 15.5h2" stroke="T"/>''',
  KipuIcono.notas: '''
<path d="M5 3h10l4 4v12a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Z" fill="R"/>
<path d="M5 3h10l4 4v12a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Z" stroke="T"/>
<path d="M7 9h4M7 13h7M7 17h3" stroke="T"/>
<path d="m14 17 1.5 1.5 3-3" stroke="T"/>''',
  KipuIcono.reportes: '''
<path d="M12 3a9 9 0 1 0 9 9h-9V3Z" fill="R"/>
<path d="M12 3a9 9 0 1 0 9 9h-9V3Z" stroke="T"/>
<path d="M15 2.5A7 7 0 0 1 21.5 9H15V2.5Z" stroke="T"/>''',
  KipuIcono.diario: '''
<rect x="5" y="3" width="14" height="18" rx="2.5" fill="R"/>
<rect x="5" y="3" width="14" height="18" rx="2.5" stroke="T"/>
<circle cx="12" cy="10" r="2.5" stroke="T"/>
<path d="M8.5 16.5c.6-1.8 2-2.7 3.5-2.7s2.9.9 3.5 2.7M3 7h2M3 12h2M3 17h2" stroke="T"/>''',
  KipuIcono.planificacion: '''
<rect x="4" y="4" width="16" height="17" rx="3" fill="R"/>
<rect x="4" y="4" width="16" height="17" rx="3" stroke="T"/>
<rect x="8.5" y="2.5" width="7" height="3.5" rx="1.5" stroke="T"/>
<path d="m8 13 2.5 2.5L16 10" stroke="T"/>''',
  KipuIcono.copia: '''
<path d="M7 18h10.5a4 4 0 0 0 .6-8A6 6 0 0 0 6.5 9.3 4.4 4.4 0 0 0 7 18Z" fill="R"/>
<path d="M7 18h10.5a4 4 0 0 0 .6-8A6 6 0 0 0 6.5 9.3 4.4 4.4 0 0 0 7 18Z" stroke="T"/>
<path d="M12 15.5v-5m0 0-2 2m2-2 2 2" stroke="T"/>''',
  KipuIcono.colegio: '''
<path d="M4 10h16v10H4z" fill="R"/>
<path d="M2.5 10 12 4l9.5 6M4 10v10h16V10M2 20h20" stroke="T"/>
<path d="M10 20v-4h4v4M7 13h2M15 13h2M12 4V1.8h3" stroke="T"/>''',
  KipuIcono.secciones: '''
<circle cx="12" cy="8" r="3.5" fill="R"/>
<circle cx="12" cy="8" r="3.5" stroke="T"/>
<path d="M5.5 20c.7-3.4 3.3-5.5 6.5-5.5s5.8 2.1 6.5 5.5" stroke="T"/>
<path d="M4.5 13.5A3 3 0 0 1 6 8M19.5 13.5A3 3 0 0 0 18 8M2 18c.3-1.4 1-2.5 2-3.2M22 18c-.3-1.4-1-2.5-2-3.2" stroke="T"/>''',
  KipuIcono.estudiantes: '''
<path d="M12 4 2 9l10 5 10-5-10-5Z" fill="R"/>
<path d="M12 4 2 9l10 5 10-5-10-5Z" stroke="T"/>
<path d="M6 11v5c0 1.7 2.7 3 6 3s6-1.3 6-3v-5M21 9.5V15" stroke="T"/>''',
  KipuIcono.campana: '''
<path d="M6 16V11a6 6 0 1 1 12 0v5l1.5 2h-15L6 16Z" fill="R"/>
<path d="M6 16V11a6 6 0 1 1 12 0v5l1.5 2h-15L6 16Z" stroke="T"/>
<path d="M10 21h4" stroke="T"/>''',
  KipuIcono.buscar: '''
<circle cx="11" cy="11" r="7" fill="R"/>
<circle cx="11" cy="11" r="7" stroke="T"/>
<path d="m16.5 16.5 4 4" stroke="T"/>''',
  KipuIcono.calendario: '''
<rect x="3" y="5" width="18" height="16" rx="3" fill="R"/>
<rect x="3" y="5" width="18" height="16" rx="3" stroke="T"/>
<path d="M3 10h18M8 3v4M16 3v4" stroke="T"/>
<rect x="7" y="13" width="3" height="3" rx=".8" stroke="T"/>''',
  KipuIcono.mas: '''
<circle cx="12" cy="12" r="9" fill="R"/>
<circle cx="7.5" cy="12" r="1" stroke="T"/>
<circle cx="12" cy="12" r="1" stroke="T"/>
<circle cx="16.5" cy="12" r="1" stroke="T"/>''',
  KipuIcono.ubicacion: '''
<path d="M12 21s7-6 7-11.5a7 7 0 1 0-14 0C5 15 12 21 12 21Z" fill="R"/>
<path d="M12 21s7-6 7-11.5a7 7 0 1 0-14 0C5 15 12 21 12 21Z" stroke="T"/>
<circle cx="12" cy="9.5" r="2.5" stroke="T"/>''',
  KipuIcono.editar: '''
<path d="m4 20 1-4L16 5l3 3L8 19l-4 1Z" fill="R"/>
<path d="m4 20 1-4L16 5l3 3L8 19l-4 1ZM14 7l3 3" stroke="T"/>''',
  KipuIcono.estrella: '''
<path d="m12 3 2.7 5.6 6.1.8-4.5 4.2 1.1 6.1L12 16.8l-5.4 2.9 1.1-6.1-4.5-4.2 6.1-.8L12 3Z" fill="R"/>
<path d="m12 3 2.7 5.6 6.1.8-4.5 4.2 1.1 6.1L12 16.8l-5.4 2.9 1.1-6.1-4.5-4.2 6.1-.8L12 3Z" stroke="T"/>''',
  KipuIcono.cumple: '''
<rect x="4" y="11" width="16" height="9" rx="2" fill="R"/>
<rect x="4" y="11" width="16" height="9" rx="2" stroke="T"/>
<path d="M4 15c2 1.3 4 1.3 5.3 0 1.4 1.3 4 1.3 5.4 0 1.3 1.3 3.3 1.3 5.3 0M8 11V8M12 11V8M16 11V8" stroke="T"/>
<path d="M8 5.5v-.1M12 5.5v-.1M16 5.5v-.1" stroke="T" stroke-width="2.6"/>''',
  KipuIcono.ayuda: '''
<circle cx="12" cy="12" r="9" fill="R"/>
<circle cx="12" cy="12" r="9" stroke="T"/>
<path d="M9.5 9.5a2.5 2.5 0 1 1 3.6 2.2c-.7.4-1.1 1-1.1 1.8M12 16.5v.1" stroke="T"/>''',
  KipuIcono.salir: '''
<path d="M4 5a2 2 0 0 1 2-2h7v18H6a2 2 0 0 1-2-2V5Z" fill="R"/>
<path d="M13 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h7M16 8l4 4-4 4M20 12H10" stroke="T"/>''',
  KipuIcono.ajustes: '''
<rect x="3" y="4" width="18" height="16" rx="4" fill="R"/>
<path d="M4 8h9M17 8h3M4 16h3M11 16h9" stroke="T"/>
<circle cx="15" cy="8" r="2" stroke="T"/>
<circle cx="9" cy="16" r="2" stroke="T"/>''',
  // Íconos de línea para controles (cerrar, elegir, desplegar, ir).
  KipuIcono.cerrar: '''
<path d="M6.5 6.5l11 11M17.5 6.5l-11 11" stroke="T"/>''',
  KipuIcono.check: '''
<path d="m5 12.5 4.5 4.5L19 7.5" stroke="T"/>''',
  KipuIcono.abajo: '''
<path d="m7 10 5 5 5-5" stroke="T"/>''',
  KipuIcono.arriba: '''
<path d="m7 14 5-5 5 5" stroke="T"/>''',
  KipuIcono.flecha: '''
<path d="M5 12h14M13 6l6 6-6 6" stroke="T"/>''',
  KipuIcono.agregar: '''
<path d="M12 5v14M5 12h14" stroke="T"/>''',
  KipuIcono.borrar: '''
<path d="M6 7h12l-1 12.5a2 2 0 0 1-2 1.5H9a2 2 0 0 1-2-1.5L6 7Z" fill="R"/>
<path d="M4 7h16M9.5 7V4.5h5V7M6 7l1 12.5a2 2 0 0 0 2 1.5h6a2 2 0 0 0 2-1.5L18 7M10 11v6M14 11v6" stroke="T"/>''',
  KipuIcono.ordenar: '''
<path d="M8 19V5M4.5 8.5 8 5l3.5 3.5M16 5v14M12.5 15.5 16 19l3.5-3.5" stroke="T"/>''',
  KipuIcono.aviso: '''
<path d="M10.3 4.2a2 2 0 0 1 3.4 0l7.5 13a2 2 0 0 1-1.7 3H4.5a2 2 0 0 1-1.7-3l7.5-13Z" fill="R"/>
<path d="M10.3 4.2a2 2 0 0 1 3.4 0l7.5 13a2 2 0 0 1-1.7 3H4.5a2 2 0 0 1-1.7-3l7.5-13ZM12 9.5v4M12 16.8v.1" stroke="T"/>''',
  KipuIcono.paleta: '''
<path d="M12 3a9 9 0 0 0 0 18c1.2 0 1.8-.8 1.8-1.7 0-1.2-1-1.6-1-2.6 0-1 .8-1.7 1.8-1.7h2.1A4.3 4.3 0 0 0 21 10.7C21 6.4 17 3 12 3Z" fill="R"/>
<path d="M12 3a9 9 0 0 0 0 18c1.2 0 1.8-.8 1.8-1.7 0-1.2-1-1.6-1-2.6 0-1 .8-1.7 1.8-1.7h2.1A4.3 4.3 0 0 0 21 10.7C21 6.4 17 3 12 3Z" stroke="T"/>
<circle cx="7.5" cy="11" r="1" stroke="T"/><circle cx="10" cy="7" r="1" stroke="T"/><circle cx="15" cy="7.5" r="1" stroke="T"/>''',
  KipuIcono.engranaje: '''
<circle cx="12" cy="12" r="8" fill="R"/>
<path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1" stroke="T"/>
<circle cx="12" cy="12" r="5.5" stroke="T"/>
<circle cx="12" cy="12" r="2" stroke="T"/>''',
  KipuIcono.diana: '''
<circle cx="12" cy="12" r="9" fill="R"/>
<circle cx="12" cy="12" r="9" stroke="T"/>
<circle cx="12" cy="12" r="5" stroke="T"/>
<circle cx="12" cy="12" r="1.3" stroke="T"/>''',
  KipuIcono.promedio: '''
<rect x="3" y="3" width="18" height="18" rx="4" fill="R"/>
<rect x="3" y="3" width="18" height="18" rx="4" stroke="T"/>
<path d="M8 16v-3M12 16V8M16 16v-5" stroke="T"/>''',
  KipuIcono.menu: '''
<path d="M4 7h16M4 12h16M4 17h10" stroke="T"/>''',
  KipuIcono.sonrisa: '''
<circle cx="12" cy="12" r="9" fill="R"/>
<circle cx="12" cy="12" r="9" stroke="T"/>
<path d="M8.5 14c.9 1.3 2.1 2 3.5 2s2.6-.7 3.5-2M9.3 9.6v.4M14.7 9.6v.4" stroke="T"/>''',
  KipuIcono.equipo: '''
<circle cx="12" cy="8" r="3" fill="R"/>
<circle cx="12" cy="8" r="3" stroke="T"/>
<path d="M7 19.5c.6-3 2.6-4.8 5-4.8s4.4 1.8 5 4.8M5.5 7.7a2.3 2.3 0 1 0 .1 4.6M18.5 7.7a2.3 2.3 0 1 1-.1 4.6M2.5 18c.3-1.8 1.4-3 3-3.3M21.5 18c-.3-1.8-1.4-3-3-3.3" stroke="T"/>''',
  KipuIcono.calculadora: '''
<rect x="5" y="3" width="14" height="18" rx="3" fill="R"/>
<rect x="5" y="3" width="14" height="18" rx="3" stroke="T"/>
<path d="M8.5 7.5h7M9 12h.01M12 12h.01M15 12h.01M9 16h.01M12 16h.01M15 16h.01" stroke="T"/>''',
  KipuIcono.columna: '''
<rect x="3.5" y="4" width="7" height="16" rx="2.5" fill="R"/>
<rect x="3.5" y="4" width="7" height="16" rx="2.5" stroke="T"/>
<path d="M14.5 8h6M17.5 5v6M14.5 16h6" stroke="T"/>''',
  KipuIcono.chincheta: '''
<path d="M9 3.5h6l-1 5.5 3 3H7l3-3-1-5.5Z" fill="R"/>
<path d="M9 3.5h6l-1 5.5 3 3H7l3-3-1-5.5ZM12 12v8.5" stroke="T"/>''',
  KipuIcono.camara: '''
<path d="M4 8.5A2 2 0 0 1 6 6.5h2l1.5-2h5l1.5 2h2a2 2 0 0 1 2 2V18a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V8.5Z" fill="R"/>
<path d="M4 8.5A2 2 0 0 1 6 6.5h2l1.5-2h5l1.5 2h2a2 2 0 0 1 2 2V18a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V8.5Z" stroke="T"/>
<circle cx="12" cy="13" r="3.3" stroke="T"/>''',
  KipuIcono.microfono: '''
<rect x="9" y="3.5" width="6" height="11" rx="3" fill="R"/>
<path d="M12 3.5a3 3 0 0 1 3 3v5a3 3 0 0 1-6 0v-5a3 3 0 0 1 3-3ZM5.8 11.5a6.2 6.2 0 0 0 12.4 0M12 17.7v3M9 20.7h6" stroke="T"/>''',
  KipuIcono.pegar: '''
<rect x="5.5" y="5" width="13" height="16" rx="3" fill="R"/>
<rect x="5.5" y="5" width="13" height="16" rx="3" stroke="T"/>
<path d="M9 5V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v1M9 11h6M9 15h4" stroke="T"/>''',
  KipuIcono.participa: '''
<path d="M8 13V6.5a1.5 1.5 0 0 1 3 0V12M11 11V5a1.5 1.5 0 0 1 3 0v6M14 11V6.5a1.5 1.5 0 0 1 3 0V14c0 4-2.5 6.5-6 6.5-2.7 0-4.3-1.4-5.6-3.6L4 13.8a1.5 1.5 0 0 1 2.6-1.5L8 14" fill="R"/>
<path d="M8 13V6.5a1.5 1.5 0 0 1 3 0V12M11 11V5a1.5 1.5 0 0 1 3 0v6M14 11V6.5a1.5 1.5 0 0 1 3 0V14c0 4-2.5 6.5-6 6.5-2.7 0-4.3-1.4-5.6-3.6L4 13.8a1.5 1.5 0 0 1 2.6-1.5L8 14" stroke="T"/>''',
  KipuIcono.corazon: '''
<path d="M12 20s-7.5-4.6-7.5-10A4.3 4.3 0 0 1 12 7.3 4.3 4.3 0 0 1 19.5 10c0 5.4-7.5 10-7.5 10Z" fill="R"/>
<path d="M12 20s-7.5-4.6-7.5-10A4.3 4.3 0 0 1 12 7.3 4.3 4.3 0 0 1 19.5 10c0 5.4-7.5 10-7.5 10Z" stroke="T"/>''',
  KipuIcono.mochila: '''
<rect x="5" y="7" width="14" height="14" rx="3.5" fill="R"/>
<rect x="5" y="7" width="14" height="14" rx="3.5" stroke="T"/>
<path d="M9 7V5.5a3 3 0 0 1 6 0V7M8.5 13h7M12 13v2" stroke="T"/>''',
  KipuIcono.charla: '''
<path d="M4.5 6.5a2 2 0 0 1 2-2h11a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H11l-4 3.5v-3.5h-.5a2 2 0 0 1-2-2v-7Z" fill="R"/>
<path d="M4.5 6.5a2 2 0 0 1 2-2h11a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H11l-4 3.5v-3.5h-.5a2 2 0 0 1-2-2v-7ZM9 9.5h6M9 12h3.5" stroke="T"/>''',
  KipuIcono.celular: '''
<rect x="7" y="3" width="10" height="18" rx="2.5" fill="R"/>
<rect x="7" y="3" width="10" height="18" rx="2.5" stroke="T"/>
<path d="M11 17.5h2" stroke="T"/>''',
  KipuIcono.libro: '''
<path d="M5 5a2 2 0 0 1 2-2h11v15H7a2 2 0 0 0-2 2V5Z" fill="R"/>
<path d="M5 20V5a2 2 0 0 1 2-2h11v15H7a2 2 0 0 0-2 2Zm0 0a2 2 0 0 0 2 1h11v-3M9 7.5h5" stroke="T"/>''',
  KipuIcono.deshacer: '''
<path d="M8 7 4 11l4 4M4 11h10a5 5 0 0 1 0 10h-3" stroke="T"/>''',
  KipuIcono.izquierda: '''
<path d="m15 5-7 7 7 7" stroke="T"/>''',
  KipuIcono.derecha: '''
<path d="m9 5 7 7-7 7" stroke="T"/>''',
  KipuIcono.obras: '''
<path d="M4 20h16l-8-15-8 15Z" fill="R"/>
<path d="M4 20h16l-8-15-8 15ZM7.5 14h9M6 17h12" stroke="T"/>''',
  KipuIcono.whatsapp: '''
<path d="M4 20l1.3-4A8 8 0 1 1 8.6 19L4 20Z" fill="R"/>
<path d="M4 20l1.3-4A8 8 0 1 1 8.6 19L4 20Z" stroke="T"/>
<path d="M9.2 8.6c-.3 2.8 2.8 6 5.9 6l.9-1.4-1.9-.9-.9.7c-1-.5-1.8-1.3-2.3-2.3l.7-.9-.8-1.9-1.6.7Z" stroke="T"/>''',
  KipuIcono.llamar: '''
<path d="M6.2 3.5h2.6l1.8 4.6-2.3 1.4a11 11 0 0 0 6.2 6.2l1.4-2.3 4.6 1.8v2.6a2.7 2.7 0 0 1-2.7 2.7A15.3 15.3 0 0 1 3.5 6.2a2.7 2.7 0 0 1 2.7-2.7Z" fill="R"/>
<path d="M6.2 3.5h2.6l1.8 4.6-2.3 1.4a11 11 0 0 0 6.2 6.2l1.4-2.3 4.6 1.8v2.6a2.7 2.7 0 0 1-2.7 2.7A15.3 15.3 0 0 1 3.5 6.2a2.7 2.7 0 0 1 2.7-2.7Z" stroke="T"/>''',
  KipuIcono.llave: '''
<circle cx="8" cy="15" r="4.5" fill="R"/>
<circle cx="8" cy="15" r="4.5" stroke="T"/>
<path d="m11.3 11.7 8.2-8.2M16.5 6.5l2.2 2.2M14 9l2 2" stroke="T"/>''',
  KipuIcono.candado: '''
<rect x="5" y="10" width="14" height="11" rx="3" fill="R"/>
<rect x="5" y="10" width="14" height="11" rx="3" stroke="T"/>
<path d="M8 10V7.5a4 4 0 0 1 8 0V10M12 14.5v2.5" stroke="T"/>''',
  KipuIcono.correo: '''
<rect x="3" y="5" width="18" height="14" rx="3" fill="R"/>
<rect x="3" y="5" width="18" height="14" rx="3" stroke="T"/>
<path d="M3.8 7.5 12 13l8.2-5.5" stroke="T"/>''',
  KipuIcono.ojo: '''
<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12Z" fill="R"/>
<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12Z" stroke="T"/>
<circle cx="12" cy="12" r="3" stroke="T"/>''',
  KipuIcono.ojoCerrado: '''
<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12Z" fill="R"/>
<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12Z" stroke="T"/>
<path d="M4 4l16 16" stroke="T"/>''',
  KipuIcono.refrescar: '''
<path d="M19.5 11A7.5 7.5 0 0 0 6 6.5L4.5 8M4.5 4v4h4M4.5 13A7.5 7.5 0 0 0 18 17.5l1.5-1.5M19.5 20v-4h-4" stroke="T"/>''',
  KipuIcono.numeral: '''
<rect x="3" y="4" width="18" height="16" rx="4" fill="R"/>
<rect x="3" y="4" width="18" height="16" rx="4" stroke="T"/>
<path d="m10.3 8-1.4 8M15.1 8l-1.4 8M7.6 10.6h9.4M7 13.4h9.4" stroke="T"/>''',
  // Instrumentos de evaluación: cada tipo con su propia forma.
  // Rúbrica: tabla de criterios × niveles.
  KipuIcono.rubrica: '''
<path d="M6 4h12a3 3 0 0 1 3 3v2H3V7a3 3 0 0 1 3-3Z" fill="R"/>
<rect x="3" y="4" width="18" height="16" rx="3" stroke="T"/>
<path d="M3 9h18M3 14.5h18M9 4v16M15 4v16" stroke="T"/>''',
  // Lista de cotejo: casillas marcadas y una por marcar.
  KipuIcono.cotejo: '''
<rect x="3" y="3" width="4.5" height="4.5" rx="1.3" fill="R"/>
<rect x="3" y="10" width="4.5" height="4.5" rx="1.3" fill="R"/>
<rect x="3" y="3" width="4.5" height="4.5" rx="1.3" stroke="T"/>
<rect x="3" y="10" width="4.5" height="4.5" rx="1.3" stroke="T"/>
<rect x="3" y="17" width="4.5" height="4.5" rx="1.3" stroke="T"/>
<path d="m4.2 5.4 1 1 1.6-1.9M4.2 12.4l1 1 1.6-1.9" stroke="T"/>
<path d="M11 5.25h10M11 12.25h10M11 19.25h6" stroke="T"/>''',
  // Escala de valoración: medidor de niveles.
  KipuIcono.escalaValoracion: '''
<path d="M3.5 17a8.5 8.5 0 0 1 17 0Z" fill="R"/>
<path d="M3.5 17a8.5 8.5 0 0 1 17 0M2.5 20h19" stroke="T"/>
<path d="M6 11.6l1.2.9M12 8.5V10M18 11.6l-1.2.9M12 17l3.8-5" stroke="T"/>
<circle cx="12" cy="17" r="1.2" stroke="T"/>''',
  // Examen: hoja de respuestas con alternativas marcadas.
  KipuIcono.examen: '''
<path d="M13 21H6a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h8l4 4v4" fill="R"/>
<path d="M13 21H6a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h8l4 4v4" stroke="T"/>
<path d="M14 3v4h4M7.5 9.5h6M7.5 13h4" stroke="T"/>
<circle cx="17.5" cy="17.5" r="4" fill="R"/>
<circle cx="17.5" cy="17.5" r="4" stroke="T"/>
<path d="m15.7 17.6 1.3 1.3 2.4-2.6" stroke="T"/>''',
  KipuIcono.carpeta: '''
<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7Z" fill="R"/>
<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7Z" stroke="T"/>
<path d="M3 10h18" stroke="T"/>''',
  KipuIcono.ficha: '''
<rect x="3" y="5" width="18" height="14" rx="3" fill="R"/>
<rect x="3" y="5" width="18" height="14" rx="3" stroke="T"/>
<circle cx="9" cy="11" r="2" stroke="T"/>
<path d="M6 16c.8-1.5 1.8-2 3-2s2.2.5 3 2M15 10h3M15 13h3" stroke="T"/>''',
  KipuIcono.apuntes: '''
<path d="M5 4h10l4 4v12H5V4Z" fill="R"/>
<path d="M5 4h10l4 4v12H5V4Z" stroke="T"/>
<path d="M9 11h6M9 15h4" stroke="T"/>''',
  KipuIcono.familia: '''
<circle cx="8" cy="7" r="3" fill="R"/>
<circle cx="17" cy="9" r="2.4" fill="R"/>
<circle cx="8" cy="7" r="3" stroke="T"/>
<circle cx="17" cy="9" r="2.4" stroke="T"/>
<path d="M2.5 19c.7-3.5 2.8-5.5 5.5-5.5s4.8 2 5.5 5.5M14 15c.6-1.5 1.7-2.3 3-2.3 2 0 3.5 1.8 4 4.5" stroke="T"/>''',
  KipuIcono.enviar: '''
<path d="M3.5 11.5 20.5 4l-6 16.5-3.2-6.8-7.8-2.2Z" fill="R"/>
<path d="M3.5 11.5 20.5 4l-6 16.5-3.2-6.8-7.8-2.2ZM11.3 13.7 20.5 4" stroke="T"/>''',
  KipuIcono.copiar: '''
<rect x="8" y="8" width="12" height="12" rx="3" fill="R"/>
<rect x="8" y="8" width="12" height="12" rx="3" stroke="T"/>
<path d="M16 8V6.5A2.5 2.5 0 0 0 13.5 4h-7A2.5 2.5 0 0 0 4 6.5v7A2.5 2.5 0 0 0 6.5 16H8" stroke="T"/>''',
  KipuIcono.dado: '''
<rect x="3.5" y="3.5" width="17" height="17" rx="4.5" fill="R"/>
<rect x="3.5" y="3.5" width="17" height="17" rx="4.5" stroke="T"/>
<path d="M8.5 8.5h.01M15.5 8.5h.01M12 12h.01M8.5 15.5h.01M15.5 15.5h.01" stroke="T" stroke-width="3"/>''',
  KipuIcono.descargar: '''
<path d="M4 14.5v3A2.5 2.5 0 0 0 6.5 20h11a2.5 2.5 0 0 0 2.5-2.5v-3Z" fill="R"/>
<path d="M4 14.5v3A2.5 2.5 0 0 0 6.5 20h11a2.5 2.5 0 0 0 2.5-2.5v-3" stroke="T"/>
<path d="M12 4v10.5M7.5 10 12 14.5 16.5 10" stroke="T"/>''',
};

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

class KipuIcon extends StatelessWidget {
  final KipuIcono icono;
  final double size;
  final Color? color;

  const KipuIcon(this.icono, {super.key, this.size = 24, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? Colors.black;
    final hex = _hex(c);
    final cuerpo = _svg[icono]!
        .replaceAll('fill="R"', 'fill="$hex" fill-opacity="0.22" stroke="none"')
        .replaceAll('stroke="T"', 'stroke="$hex" fill="none"');
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
      'stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'
      '$cuerpo</svg>',
      width: size,
      height: size,
    );
  }
}
