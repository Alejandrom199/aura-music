import 'dart:convert';

import 'package:flutter/painting.dart';

/// Proporción de los videos de YouTube.
const double _videoAspectRatio = 16 / 9;

/// CSS que se inyecta en la página del reproductor (es nuestra; el iframe
/// de YouTube va adentro) para darle la forma del diseño:
/// - esquinas redondeadas con [borderRadius] y fondo transparente, para que
///   se vea la app detrás de las esquinas;
/// - recorte tipo "cover": el video llena [viewport] sin franjas negras,
///   recortando lo que sobra a los lados o arriba/abajo.
///
/// Hace falta porque el WebView se dibuja en una capa aparte y un
/// `ClipRRect` de Flutter no lo recorta.
String youtubePlayerMaskCss(Size viewport, BorderRadius borderRadius) {
  final viewportAspect = viewport.width / viewport.height;
  // Porcentaje del contenedor que ocupa el iframe para cubrirlo entero.
  final widthPercent = viewportAspect < _videoAspectRatio
      ? 100 * _videoAspectRatio / viewportAspect
      : 100.0;
  final heightPercent = viewportAspect < _videoAspectRatio
      ? 100.0
      : 100 * viewportAspect / _videoAspectRatio;
  final leftPercent = (100 - widthPercent) / 2;
  final topPercent = (100 - heightPercent) / 2;

  final radius = [
    borderRadius.topLeft.x,
    borderRadius.topRight.x,
    borderRadius.bottomRight.x,
    borderRadius.bottomLeft.x,
  ].map((r) => '${_fmt(r)}px').join(' ');

  return 'html,body{background:transparent!important;overflow:hidden!important;}'
      '.embed-container{position:absolute;inset:0;overflow:hidden;'
      'border-radius:$radius;'
      // Sin esto Chromium no recorta el iframe con border-radius.
      '-webkit-mask-image:-webkit-radial-gradient(white,black);}'
      '.embed-container iframe{'
      'width:${_fmt(widthPercent)}%!important;'
      'height:${_fmt(heightPercent)}%!important;'
      'left:${_fmt(leftPercent)}%!important;'
      'top:${_fmt(topPercent)}%!important;}';
}

/// JavaScript que aplica (o reemplaza) [css] en la página del reproductor.
String applyPlayerMaskScript(String css) {
  return '(function(){'
      'var s=document.getElementById("app-player-mask");'
      'if(!s){s=document.createElement("style");s.id="app-player-mask";'
      'document.head.appendChild(s);}'
      's.textContent=${jsonEncode(css)};'
      '})();';
}

String _fmt(double value) => value.toStringAsFixed(2);
