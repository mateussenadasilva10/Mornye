import 'package:material_ui/material_ui.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/models/theme_settings.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/widgets/app_icon.dart';
import 'package:mornye/widgets/settings_group.dart';

/// A visual choice, separate from the two original adaptive settings rows.
class MusicStyleChoices extends StatelessWidget {
  const MusicStyleChoices({
    super.key,
    required this.selected,
    required this.onSelect,
  });
  final AppThemeStyle selected;
  final ValueChanged<AppThemeStyle> onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          for (final style in AppThemeStyle.values)
            if (style.musicTheme case final music?)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: SettingsSearchTarget(
                    label: style.label,
                    child: Semantics(
                      button: true,
                      selected: selected == style,
                      label:
                          '${style.label}, ${context.l10n.appearanceThemeDark}',
                      excludeSemantics: true,
                      onTap: () => onSelect(style),
                      child: Material(
                        color: music.surface,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          side: BorderSide(
                            color: selected == style
                                ? music.selected
                                : Colors.white24,
                            width: selected == style ? 2 : .5,
                          ),
                          borderRadius: BorderRadius.circular(music.cardRadius),
                        ),
                        child: InkWell(
                          onTap: () => onSelect(style),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AspectRatio(
                                aspectRatio: 1.14,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    CustomPaint(
                                      painter: MusicCoverPreview(music),
                                    ),
                                    if (style == selected)
                                      PositionedDirectional(
                                        top: 7,
                                        end: 7,
                                        child: DecoratedBox(
                                          decoration: const BoxDecoration(
                                            color: Colors.black,
                                            shape: BoxShape.circle,
                                          ),
                                          child: AppIcon(
                                            Icons.check_circle,
                                            color: music.selected,
                                            size: 23,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                  horizontal: 6,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    style.label,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 14,
                                      letterSpacing: music.tidal ? 1.6 : 0,
                                      color: selected == style
                                          ? music.selected
                                          : Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// Original sample art for the selector. No track or audio attributes are invented.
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
