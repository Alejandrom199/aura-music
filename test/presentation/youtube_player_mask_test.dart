import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/presentation/widgets/youtube_player_mask.dart';

void main() {
  group('youtubePlayerMaskCss', () {
    test('en un cuadrado el video 16:9 se agranda a lo ancho y se centra', () {
      final css = youtubePlayerMaskCss(
        const Size(300, 300),
        BorderRadius.circular(19),
      );

      // 100 * (16/9) / 1 = 177.78 % de ancho; sobra 77.78 % → -38.89 % a cada lado.
      expect(css, contains('width:177.78%!important'));
      expect(css, contains('height:100.00%!important'));
      expect(css, contains('left:-38.89%!important'));
      expect(css, contains('top:0.00%!important'));
      expect(css, contains('border-radius:19.00px 19.00px 19.00px 19.00px'));
    });

    test('en un rectángulo más ancho que 16:9 se recorta arriba y abajo', () {
      final css = youtubePlayerMaskCss(const Size(400, 150), BorderRadius.zero);

      expect(css, contains('width:100.00%!important'));
      expect(css, contains('left:0.00%!important'));
      expect(css, contains('height:150.00%!important'));
      expect(css, contains('top:-25.00%!important'));
    });

    test('respeta radios distintos por esquina', () {
      final css = youtubePlayerMaskCss(
        const Size(320, 220),
        const BorderRadius.vertical(top: Radius.circular(19)),
      );

      expect(css, contains('border-radius:19.00px 19.00px 0.00px 0.00px'));
    });

    test('el fondo de la página queda transparente', () {
      final css = youtubePlayerMaskCss(const Size(200, 200), BorderRadius.zero);

      expect(css, contains('background:transparent'));
    });
  });

  test('applyPlayerMaskScript escapa el CSS como string de JS', () {
    final script = applyPlayerMaskScript('a"b');

    expect(script, contains(r's.textContent="a\"b";'));
  });
}
