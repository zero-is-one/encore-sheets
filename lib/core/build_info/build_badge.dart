import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'build_info.dart';

/// Debug builds: a small label in the bottom-left corner over every screen,
/// with the slot, commit and load time ([buildInfo]), so it's clear which
/// checkout a shared test tablet is showing. Tap it to shrink it to a dot in
/// the slot's colour, and again to bring it back. Not shown in release
/// builds, or when the build has no [BuildInfo] (not built by
/// `tool/tablet.ps1`).
class BuildBadge extends StatefulWidget {
  const BuildBadge({required this.child, super.key});

  final Widget child;

  @override
  State<BuildBadge> createState() => _BuildBadgeState();
}

class _BuildBadgeState extends State<BuildBadge> {
  bool _small = false;

  @override
  Widget build(BuildContext context) {
    if (kReleaseMode) return widget.child;
    return ValueListenableBuilder(
      valueListenable: buildInfo,
      builder: (context, info, child) {
        if (!info.known) return child!;
        final inset = MediaQuery.paddingOf(context);
        return Stack(
          children: [
            child!,
            Positioned(
              left: inset.left + 6,
              bottom: inset.bottom + 6,
              child: GestureDetector(
                onTap: () => setState(() => _small = !_small),
                child: _small ? _dot(info) : _label(info),
              ),
            ),
          ],
        );
      },
      child: widget.child,
    );
  }

  Widget _dot(BuildInfo info) => Container(
    width: 12,
    height: 12,
    decoration: BoxDecoration(
      color: info.color ?? EncoreColors.white(0.5),
      shape: BoxShape.circle,
      border: Border.all(color: EncoreColors.ink, width: 1.5),
    ),
  );

  Widget _label(BuildInfo info) {
    final time = info.loadedAt;
    final parts = [
      if (info.slot.isNotEmpty) info.slot,
      info.commitLabel,
      if (time != null) '${info.kind} ${_hhmm(time)}',
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: EncoreColors.white(0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _dot(info),
          const SizedBox(width: 6),
          Text(
            parts.join(' · '),
            textDirection: TextDirection.ltr,
            style: EncoreText.sans(
              size: 11,
              color: info.dirty ? EncoreColors.amber : EncoreColors.white(0.8),
            ),
          ),
        ],
      ),
    );
  }

  static String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';
}
