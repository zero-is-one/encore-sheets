import 'dart:ui' as ui;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Sticky header: (menu), search, Select, Import, avatar.
class LibraryTopBar extends StatelessWidget {
  const LibraryTopBar({
    required this.horizontalPadding,
    required this.showMenu,
    required this.selecting,
    required this.onMenu,
    required this.onSearch,
    required this.onSelect,
    required this.onImport,
    required this.importKey,
    super.key,
  });

  final double horizontalPadding;
  final bool showMenu;
  final bool selecting;
  final VoidCallback onMenu;
  final ValueChanged<String> onSearch;
  final VoidCallback onSelect;
  final VoidCallback onImport;
  final GlobalKey importKey;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 640;
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          height: 72,
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          decoration: BoxDecoration(
            color: EncoreColors.night.withValues(alpha: 0.85),
            border: Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
          ),
          child: Row(
            children: [
              if (showMenu) ...[
                SizedBox.square(
                  dimension: 44,
                  child: Tap(
                    onTap: onMenu,
                    child: const Center(
                      child: Fa(
                        FontAwesomeIcons.bars,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: _SearchBox(
                  onChanged: onSearch,
                  showKeyHint: width >= 768,
                ),
              ),
              const SizedBox(width: 12),
              SoftButton(
                icon: FontAwesomeIcons.squareCheck,
                label: wide ? 'Select' : null,
                active: selecting,
                onTap: onSelect,
              ),
              const SizedBox(width: 12),
              AmberButton(
                key: importKey,
                icon: FontAwesomeIcons.plus,
                label: wide ? 'Import' : '',
                glow: true,
                onTap: onImport,
              ),
              if (width >= 768) ...[const SizedBox(width: 12), const _Avatar()],
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.onChanged, required this.showKeyHint});

  final ValueChanged<String> onChanged;
  final bool showKeyHint;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: EncoreColors.white(0.1)),
      ),
      child: Row(
        children: [
          Fa(
            FontAwesomeIcons.magnifyingGlass,
            size: 15,
            color: EncoreColors.white(0.45),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              cursorColor: EncoreColors.amber,
              style: EncoreText.sans(size: 15, color: Colors.white),
              decoration: InputDecoration.collapsed(
                hintText: 'Search scores, composers, setlists, tags…',
                hintStyle: EncoreText.sans(
                  size: 15,
                  color: EncoreColors.white(0.35),
                ),
              ),
            ),
          ),
          if (showKeyHint)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: EncoreColors.white(0.15)),
              ),
              child: Text(
                '/',
                style: EncoreText.sans(
                  size: 11,
                  color: EncoreColors.white(0.35),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8E5B9E), Color(0xFFB0644A)],
        ),
        border: Border.all(color: EncoreColors.white(0.1), width: 2),
      ),
      child: Center(
        child: Text(
          'PR',
          style: EncoreText.sans(
            size: 14,
            weight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
