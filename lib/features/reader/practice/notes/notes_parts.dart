import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../marks/practice_notes.dart';
import '../practice_tool_strip.dart';
import 'sticky_note.dart';

/// A panel of notes: the field for a new one ([composer]) on top, clear of
/// the on-screen keyboard, then the [list], which scrolls. It takes what's
/// left below [top] down to the keyboard.
class NotesLayout extends StatelessWidget {
  const NotesLayout({
    required this.top,
    required this.composer,
    required this.notes,
    required this.scroll,
    required this.list,
    super.key,
  });

  /// Distance from the top of the screen to the popover.
  final double top;
  final Widget composer;

  /// The list builds again when these change.
  final Listenable notes;
  final ScrollController scroll;
  final List<Widget> Function(AppLocalizations l10n) list;

  @override
  Widget build(BuildContext context) {
    // What's left below the popover's heading, down to the keyboard.
    final room =
        MediaQuery.sizeOf(context).height -
        top -
        math.max(
          MediaQuery.paddingOf(context).bottom,
          MediaQuery.viewInsetsOf(context).bottom,
        ) -
        70 -
        PracticeToolStrip.extraIn(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: room.clamp(200, 560)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          composer,
          const SizedBox(height: 12),
          Flexible(
            child: ListenableBuilder(
              listenable: notes,
              // Not a lazy list: a note being edited stays the same one as
              // it moves between sections.
              builder: (context, _) => SingleChildScrollView(
                controller: scroll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: list(context.l10n),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The field for a new note, where it will belong ([scope]) and Add.
class NoteComposer extends StatelessWidget {
  const NoteComposer({
    required this.draft,
    required this.focus,
    required this.scope,
    required this.onChanged,
    required this.onAdd,
    super.key,
  });

  final TextEditingController draft;
  final FocusNode focus;
  final Widget scope;
  final ValueChanged<String> onChanged;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => TextFieldTapRegion(
    child: Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 8, 8),
      decoration: BoxDecoration(
        color: EncoreColors.fillRaised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          NoteField(
            controller: draft,
            focusNode: focus,
            color: EncoreColors.textPrimary,
            hint: context.l10n.notesWrite,
            onChanged: onChanged,
            onEnter: onAdd,
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(child: scope),
              ListenableBuilder(
                listenable: draft,
                builder: (context, _) => AmberButton(
                  label: context.l10n.commonAdd,
                  height: 40,
                  radius: 10,
                  fontSize: TextSize.callout,
                  horizontal: 14,
                  onTap: draft.text.trim().isEmpty ? null : onAdd,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class NotesHeading extends StatelessWidget {
  const NotesHeading(this.text, {this.first = false, super.key});

  final String text;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: first ? 0 : 8, bottom: 8),
    child: Text(text.toUpperCase(), style: EncoreText.label()),
  );
}

/// Says that there are no notes here.
class NoNotes extends StatelessWidget {
  const NoNotes(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: EncoreText.sans(
      size: TextSize.callout,
      color: EncoreColors.textMuted,
    ),
  );
}

/// Another page or piece that has notes: its name and, until it's [open],
/// how the first one starts.
class NotesFold extends StatelessWidget {
  const NotesFold({
    required this.label,
    required this.notes,
    required this.open,
    required this.onTap,
    super.key,
  });

  final String label;
  final List<PracticeNote> notes;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      expanded: open,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: EncoreColors.fill,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: LayoutBuilder(
            builder: (context, c) => Row(
              spacing: 8,
              children: [
                AppIcon(
                  open ? TablerIcons.chevron_down : TablerIcons.chevron_right,
                  directional: !open,
                  color: EncoreColors.textSecondary,
                ),
                // A long title leaves the note some room.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: c.maxWidth * (open ? 0.75 : 0.5),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      weight: FontWeight.w600,
                      color: EncoreColors.textPrimary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    open ? '' : notes.first.text.replaceAll('\n', ' '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                ),
                if (notes.length > 1)
                  Text(
                    '${notes.length}',
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Under an open [NotesFold]: goes to that page or piece.
class NotesGoTo extends StatelessWidget {
  const NotesGoTo({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: Tap(
      onTap: onTap,
      radius: 8,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Text(
          label,
          style: EncoreText.sans(
            size: TextSize.callout,
            weight: FontWeight.w500,
            color: EncoreColors.amber,
          ),
        ),
      ),
    ),
  );
}
