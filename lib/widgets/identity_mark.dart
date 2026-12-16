import 'package:material_ui/material_ui.dart';
import 'package:mornye/models/theme_settings.dart';
import 'package:mornye/providers/identity_provider.dart';

class IdentityMark extends StatelessWidget {
  const IdentityMark({
    super.key,
    required this.value,
    required this.style,
    required this.size,
  });
  final AppIdentity value;
  final AppThemeStyle style;
  final double size;
  @override
  Widget build(BuildContext context) {
    final resolved = value.icon.resolve(style);
    final fallback =
        resolved == IdentityChoice.original || resolved == IdentityChoice.custom
        ? Image.asset('assets/images/logo.png', fit: BoxFit.cover)
        : CustomPaint(painter: _PresetMark(resolved));
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .25),
      child: SizedBox.square(
        dimension: size,
        child: resolved == IdentityChoice.custom && value.photo != null
            ? Image.memory(
                value.photo!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              )
            : fallback,
      ),
    );
  }
}

class _PresetMark extends CustomPainter {
  const _PresetMark(this.preset);
  final IdentityChoice preset;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 108);
    final brush = Paint();
    canvas.drawColor(switch (preset) {
      IdentityChoice.spotify => const Color(0xff101913),
      IdentityChoice.deezer => const Color(0xff200d36),
      _ => Colors.black,
    }, BlendMode.srcOver);
    if (preset == IdentityChoice.spotify) {
      canvas.drawCircle(
        const Offset(54, 54),
        38,
        brush..color = const Color(0xff28ed77),
      );
      canvas.drawPath(
        Path()
          ..moveTo(31, 52)
          ..quadraticBezierTo(40, 34, 46, 52)
          ..quadraticBezierTo(52, 70, 59, 52)
          ..quadraticBezierTo(66, 34, 72, 52)
          ..lineTo(78, 52)
          ..lineTo(78, 59)
          ..quadraticBezierTo(69, 76, 63, 59)
          ..quadraticBezierTo(57, 42, 50, 59)
          ..quadraticBezierTo(43, 76, 37, 59)
          ..lineTo(31, 59)
          ..close(),
        brush..color = const Color(0xff081b12),
      );
    } else if (preset == IdentityChoice.tidal) {
      for (final center in const [
        Offset(54, 36),
        Offset(36, 54),
        Offset(72, 54),
        Offset(54, 72),
      ]) {
        canvas.drawPath(
          Path()
            ..moveTo(center.dx, center.dy - 13)
            ..relativeLineTo(13, 13)
            ..relativeLineTo(-13, 13)
            ..relativeLineTo(-13, -13)
            ..close(),
          brush..color = Colors.white,
        );
      }
    } else {
      const colors = [
        0xff8e58ff,
        0xffcb43ff,
        0xffff40bc,
        0xffff577a,
        0xffffa648,
      ];
      for (final (i, y) in const [55.0, 42.0, 30.0, 39.0, 25.0].indexed) {
        canvas.drawRect(
          Rect.fromLTWH(23 + 13.0 * i, y, 9, 74 - y),
          brush..color = Color(colors[i]),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PresetMark oldDelegate) => oldDelegate.preset != preset;
}
