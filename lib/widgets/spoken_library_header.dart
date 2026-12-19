import 'package:material_ui/material_ui.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/utils/desktop_platform.dart';
import 'package:mornye/widgets/app_sliver_header.dart';

/// Shared by standalone spoken pages. The tab pager supplies its own toolbar.
class SpokenLibraryHeader extends StatelessWidget {
  const SpokenLibraryHeader({
    super.key,
    required this.title,
    this.actions,
    this.book = false,
  });
  final String title;
  final List<Widget>? actions;
  final bool book;

  @override
  Widget build(BuildContext context) {
    final music = context.music;
    if (music == null || isDesktopPlatform) {
      return AppSliverHeader.page(title: title, actions: actions);
    }
    final compact = MediaQuery.sizeOf(context).height < 480;
    final label = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: Colors.white,
        fontSize: compact
            ? 19
            : music.tidal
            ? 29
            : 25,
        fontWeight: music.deezer ? FontWeight.w900 : FontWeight.w700,
        letterSpacing: -.7,
      ),
    );
    return SliverAppBar(
      key: ValueKey('spoken-header-${music.style.name}'),
      backgroundColor: music.surface,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      pinned: true,
      actions: actions,
      leading: const BackButton(),
      centerTitle: music.tidal,
      titleSpacing: 0,
      title: music.deezer && !compact
          ? Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  margin: const EdgeInsetsDirectional.only(end: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xff903bea), Color(0xffe03693)],
                    ),
                  ),
                  child: Icon(
                    book ? Icons.menu_book_rounded : Icons.podcasts_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
                Expanded(child: label),
              ],
            )
          : label,
      flexibleSpace: music.spotify
          ? DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [music.highlight, music.surface],
                ),
              ),
            )
          : null,
    );
  }
}

class SpokenSectionHeading extends StatelessWidget {
  const SpokenSectionHeading({
    super.key,
    required this.music,
    required this.title,
    required this.inset,
    this.onShowAll,
    this.trailing,
    this.first = false,
  });
  final MusicTheme music;
  final String title;
  final double inset;
  final VoidCallback? onShowAll;
  final Widget? trailing;
  final bool first;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, first ? 12 : 24, inset, 12),
      child: Row(
        children: [
          if (music.deezer) ...[
            const Icon(
              Icons.graphic_eq_rounded,
              color: Color(0xffcd8bff),
              size: 21,
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: music.spotify ? 21 : 19,
                  fontWeight: music.spotify
                      ? FontWeight.w800
                      : music.tidal
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ),
          ),
          ?trailing,
          if (onShowAll != null)
            if (music.deezer)
              IconButton(
                tooltip: context.l10n.searchShowAll,
                onPressed: onShowAll,
                icon: const Icon(Icons.chevron_right, color: Colors.white),
              )
            else
              TextButton(
                onPressed: onShowAll,
                style: TextButton.styleFrom(
                  foregroundColor: music.spotify
                      ? music.accent
                      : Colors.white70,
                ),
                child: Text(context.l10n.searchShowAll),
              ),
        ],
      ),
    );
  }
}
