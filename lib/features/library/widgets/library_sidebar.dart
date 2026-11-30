import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../library_view.dart';
import 'sidebar_parts.dart';

/// Left navigation: library views, setlists, browse, sync status, settings.
class LibrarySidebar extends StatelessWidget {
  const LibrarySidebar({
    required this.view,
    required this.favoriteCount,
    required this.onSelect,
    required this.onNewSetlist,
    super.key,
  });

  final LibraryView view;
  final int favoriteCount;
  final ValueChanged<LibraryView> onSelect;
  final VoidCallback onNewSetlist;

  @override
  Widget build(BuildContext context) {
    final annotated = sampleScores.where((s) => s.annotated).length;
    return Container(
      width: 248,
      decoration: BoxDecoration(
        color: EncoreColors.ink,
        border: Border(right: BorderSide(color: EncoreColors.white(0.1))),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            const SidebarBrand(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                children: [
                  const SidebarSectionLabel('LIBRARY'),
                  _item(
                    LibraryView.all,
                    FontAwesomeIcons.layerGroup,
                    'All scores',
                    '${sampleScores.length}',
                  ),
                  _item(
                    LibraryView.recent,
                    FontAwesomeIcons.clock,
                    'Recently opened',
                    '8',
                  ),
                  _item(
                    LibraryView.favorites,
                    FontAwesomeIcons.heart,
                    'Favorites',
                    '$favoriteCount',
                  ),
                  _item(
                    LibraryView.annotated,
                    FontAwesomeIcons.penNib,
                    'Annotated',
                    '$annotated',
                  ),
                  const SizedBox(height: 24),
                  SidebarSectionLabel('SETLISTS', onAdd: onNewSetlist),
                  for (final l in sampleSetlists)
                    SidebarNavItem(
                      active: view.setlistId == l.id,
                      leading: l.active
                          ? Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: EncoreColors.amber,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: EncoreColors.amber.withValues(
                                      alpha: 0.2,
                                    ),
                                    spreadRadius: 3,
                                  ),
                                ],
                              ),
                            )
                          : null,
                      icon: FontAwesomeIcons.listOl,
                      label: l.name,
                      count: l.active
                          ? '${l.position}/${l.scoreIds.length}'
                          : '${l.scoreIds.length}',
                      countHighlight: l.active,
                      onTap: () => onSelect(LibraryView.setlist(l.id)),
                    ),
                  const SizedBox(height: 24),
                  const SidebarSectionLabel('BROWSE'),
                  SidebarNavItem(
                    icon: FontAwesomeIcons.feather,
                    label: 'Composers',
                    count: '11',
                    onTap: () {},
                  ),
                  SidebarNavItem(
                    icon: FontAwesomeIcons.bookBookmark,
                    label: 'Books & collections',
                    count: '2',
                    onTap: () {},
                  ),
                  SidebarNavItem(
                    icon: FontAwesomeIcons.tags,
                    label: 'Tags',
                    count: '9',
                    onTap: () {},
                  ),
                ],
              ),
            ),
            const SidebarFooter(),
          ],
        ),
      ),
    );
  }

  Widget _item(LibraryView v, FaIconData icon, String label, String count) =>
      SidebarNavItem(
        active: view == v,
        icon: icon,
        label: label,
        count: count,
        onTap: () => onSelect(v),
      );
}
