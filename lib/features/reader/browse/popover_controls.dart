import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';
import 'filters/filter_header_controls.dart';

/// Full-width search field under the heading of the reader's Scores and
/// Setlists popovers. With [autofocus] it takes focus as soon as it shows.
class PopoverSearchField extends StatefulWidget {
  const PopoverSearchField({
    required this.hint,
    required this.onSearch,
    this.autofocus = false,
    this.onSubmitted,
    super.key,
  });

  final String hint;
  final ValueChanged<String> onSearch;
  final bool autofocus;

  /// Enter in the field.
  final VoidCallback? onSubmitted;

  @override
  State<PopoverSearchField> createState() => _PopoverSearchFieldState();
}

class _PopoverSearchFieldState extends State<PopoverSearchField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    if (!widget.autofocus) return;
    // Asked for outright: `autofocus` gives way to whatever already has
    // focus, and the reader keeps focus for its keys and pedals.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: EncoreColors.fillRaised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EncoreColors.border),
      ),
      child: Row(
        children: [
          AppIcon(TablerIcons.search, size: 13, color: EncoreColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              focusNode: _focus,
              onChanged: (q) => widget.onSearch(q.trim()),
              onSubmitted: switch (widget.onSubmitted) {
                final submit? => (_) => submit(),
                null => null,
              },
              cursorColor: EncoreColors.amber,
              style: EncoreText.sans(size: TextSize.body, color: Colors.white),
              decoration: InputDecoration.collapsed(
                hintText: widget.hint,
                hintStyle: EncoreText.sans(
                  size: TextSize.body,
                  color: EncoreColors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Amber + icon at the top right of those popovers ("New setlist"), [label]
/// as its tooltip. [onTap] gets its screen rect, to anchor a menu.
class PopoverCreateButton extends StatelessWidget {
  const PopoverCreateButton({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final ValueChanged<Rect> onTap;

  @override
  Widget build(BuildContext context) {
    return HeaderIconButton(
      icon: TablerIcons.plus,
      tooltip: label,
      color: EncoreColors.amber,
      onTap: () => onTap(rectOf(context)),
    );
  }
}
