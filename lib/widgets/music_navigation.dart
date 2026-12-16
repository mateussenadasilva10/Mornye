import 'package:mornye/providers/identity_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mornye/widgets/identity_mark.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/theme/music_theme.dart';

/// Shell destinations retain the original router callbacks, badges and hints.
class MusicNavigation extends StatelessWidget {
  const MusicNavigation({
    super.key,
    required this.destinations,
    required this.index,
    required this.onSelect,
  });

  final List<NavigationDestination> destinations;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final music = context.music!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: music.tidal ? Colors.black : music.surface,
        border: music.tidal
            ? const Border(top: BorderSide(color: Colors.white24, width: .5))
            : null,
        gradient: music.deezer
            ? const LinearGradient(
                colors: [Color(0xff251839), Color(0xff160e26)],
              )
            : null,
        borderRadius: music.deezer
            ? const BorderRadius.vertical(top: Radius.circular(22))
            : null,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: [
              for (var i = 0; i < destinations.length; i++)
                Expanded(child: _destination(context, music, i)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _destination(BuildContext context, MusicTheme music, int i) {
    final item = destinations[i];
    final active = i == index;
    final color = active ? music.selected : const Color(0xffb8b6c0);
    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      onTap: () => onSelect(i),
      child: Tooltip(
        message: item.label,
        child: InkWell(
          onTap: () => onSelect(i),
          child: SizedBox.expand(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconTheme(
                  data: IconThemeData(
                    color: color,
                    size: music.tidal ? 23 : 26,
                  ),
                  child: active ? item.selectedIcon ?? item.icon : item.icon,
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.2,
                      color: color,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (music.deezer)
                  Container(
                    margin: const EdgeInsets.only(top: 5),
                    width: 24,
                    height: 3,
                    decoration: BoxDecoration(
                      color: active ? color : Colors.transparent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A scrolling masthead. Home and Library keep their own original actions.
class MusicHeader extends StatelessWidget {
  const MusicHeader({
    super.key,
    required this.title,
    this.actions = const [],
    this.inset = 0,
    this.home = false,
  });
  final String title;
  final List<Widget> actions;
  final double inset;
  final bool home;

  @override
  Widget build(BuildContext context) {
    final music = context.music!;
    final titleText = Semantics(
      header: true,
      child: Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.white,
          fontSize: music.tidal
              ? 25
              : music.deezer
              ? 32
              : 28,
          fontWeight: music.tidal ? FontWeight.w600 : FontWeight.w800,
          letterSpacing: -.8,
          height: 1.1,
        ),
      ),
    );
    return SliverToBoxAdapter(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: music.tidal
              ? null
              : LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [music.highlight, music.surface],
                  stops: const [0, .79],
                ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(inset + 18, 10, inset + 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (home) ...[
                      Consumer(
                        builder: (context, ref, _) => IdentityMark(
                          value: ref.watch(identityProvider),
                          style: music.style,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Consumer(
                          builder: (context, ref, _) => Text(
                            ref.watch(identityProvider).label(music.style),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: music.tidal ? 1.4 : -.5,
                            ),
                          ),
                        ),
                      ),
                    ] else
                      Expanded(child: titleText),
                    ...actions,
                  ],
                ),
                if (home) ...[
                  SizedBox(height: music.tidal ? 12 : 20),
                  titleText,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
