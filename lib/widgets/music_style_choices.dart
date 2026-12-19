import 'package:material_ui/material_ui.dart';
import 'package:mornye/models/theme_settings.dart';
import 'package:mornye/theme/music_theme.dart';

/// Uses the same size and foreground as the other style rows.
class MusicStyleMark extends StatelessWidget {
  const MusicStyleMark({
    super.key,
    required this.style,
    required this.color,
    required this.size,
  });
  final AppThemeStyle style;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _StyleMarkPainter(style, color),
  );
}

class _StyleMarkPainter extends CustomPainter {
  const _StyleMarkPainter(this.style, this.color);
  final AppThemeStyle style;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = color;
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    switch (style) {
      case AppThemeStyle.spotify:
        canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());
        canvas.drawCircle(const Offset(12, 12), 10.5, ink);
        final cut = Paint()
          ..blendMode = BlendMode.clear
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        for (int i = 0; i < 3; i++) {
          final y = 8.8 + 3.6 * i;
          canvas.drawPath(
            Path()
              ..moveTo(5.0 + i, y)
              ..quadraticBezierTo(12, y - 2.1 + i * .15, 19.0 - i, y + 1.25),
            cut..strokeWidth = 2.15 - .35 * i,
          );
        }
        canvas.restore();
      case AppThemeStyle.tidal:
        for (final center in const [
          Offset(4.5, 8.25),
          Offset(12, 8.25),
          Offset(19.5, 8.25),
          Offset(12, 15.75),
        ]) {
          final Offset(:dx, :dy) = center;
          canvas.drawPath(
            Path()
              ..moveTo(dx, dy - 3.75)
              ..lineTo(dx + 3.75, dy)
              ..lineTo(dx, dy + 3.75)
              ..lineTo(dx - 3.75, dy)
              ..close(),
            ink,
          );
        }
      case AppThemeStyle.deezer:
        for (int i = 0; i < 9; i++) {
          final d = (4 - i).abs();
          final top = const [7.8, 5.1, 3.8, 4.5, 7.2][d];
          final bar = Rect.fromLTRB(
            1.4 + 2.4 * i,
            top,
            3.4 + 2.4 * i,
            21.2 - d * 2.25,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(bar, const Radius.circular(1)),
            ink,
          );
        }
      case AppThemeStyle.material:
      case AppThemeStyle.mornye:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StyleMarkPainter oldDelegate) =>
      oldDelegate.style != style || oldDelegate.color != color;
}

/// Sample artwork for the now-playing preview.
class MusicCoverPreview extends CustomPainter {
  const MusicCoverPreview(this.music);
  final MusicTheme music;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sky = music.spotify
        ? const [Color(0xff123142), Color(0xffe77865), Color(0xffffc070)]
        : music.tidal
        ? const [Color(0xff08090a), Color(0xff55585b), Color(0xffa9a9a9)]
        : const [Color(0xff5414c3), Color(0xffed399d), Color(0xffff9056)];
    final paint = Paint();
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: const Alignment(0, .45),
          colors: sky,
        ).createShader(rect),
    );
    paint.shader = null;
    canvas.drawCircle(
      Offset(w * (music.spotify ? .71 : .44), h * .45),
      w * (music.tidal ? .32 : .19),
      paint
        ..color = music.tidal
            ? const Color(0xffddddda)
            : const Color(0xffffdd91),
    );
    if (music.tidal) {
      canvas.drawCircle(
        Offset(w * .34, h * .4),
        w * .29,
        paint..color = const Color(0xff444547),
      );
    }
    for (var i = 0; i < 4; i++) {
      final y = h * (.5 + .11 * i);
      final ridge = Path()
        ..moveTo(0, h)
        ..lineTo(0, y)
        ..cubicTo(w * .26, y - h * .24, w * .38, y + h * .28, w * .68, y)
        ..quadraticBezierTo(w * .9, y - h * .15, w, y - h * .04)
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        ridge,
        paint
          ..color = Color.lerp(
            music.deezer
                ? const Color(0xffa13af5)
                : music.tidal
                ? const Color(0xff64676b)
                : const Color(0xff366671),
            music.surface,
            (i + 1) / 4,
          )!,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MusicCoverPreview oldDelegate) =>
      music.style != oldDelegate.music.style;
}
