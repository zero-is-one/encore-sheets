import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../imslp_models.dart';
import 'imslp_parts.dart';

/// The details a score from IMSLP gets, filled in from the work page and
/// changed on the confirm step.
class ImslpDetails {
  ImslpDetails.of(ImslpWork work, ImslpFile file, AppLocalizations l10n)
    : title = TextEditingController(text: work.fullTitle),
      composer = TextEditingController(text: imslpPersonName(work.composer)),
      key = TextEditingController(text: _key(work.key, l10n)),
      period = TextEditingController(text: work.style),
      tags = [
        for (final t in work.instrumentation.split(RegExp(r'\s*[,;]\s*')))
          if (t.isNotEmpty && t.length <= 24) _capital(t),
        if (file.kind == ImslpFileKind.parts) l10n.imslpKindParts,
        'IMSLP',
      ];

  final TextEditingController title;
  final TextEditingController composer;
  final TextEditingController key;
  final TextEditingController period;
  final List<String> tags;

  void dispose() {
    title.dispose();
    composer.dispose();
    key.dispose();
    period.dispose();
  }

  static String _key(String key, AppLocalizations l10n) {
    final k = imslpKey(key);
    if (k == null) return key;
    return k.minor
        ? l10n.detailsKeyMinor(k.note)
        : l10n.detailsKeyMajor(k.note);
  }

  static String _capital(String s) => s[0].toUpperCase() + s.substring(1);
}

/// The IMSLP popup's third step: the chosen file and the details its score
/// will get, each one editable.
class ImslpConfirmStep extends StatefulWidget {
  const ImslpConfirmStep({
    required this.file,
    required this.details,
    super.key,
  });

  final ImslpFile file;
  final ImslpDetails details;

  @override
  State<ImslpConfirmStep> createState() => _ImslpConfirmStepState();
}

class _ImslpConfirmStepState extends State<ImslpConfirmStep> {
  final _tag = TextEditingController();

  @override
  void dispose() {
    _tag.dispose();
    super.dispose();
  }

  void _addTag(String t) {
    final tag = t.trim();
    _tag.clear();
    if (tag.isEmpty || widget.details.tags.contains(tag)) return;
    setState(() => widget.details.tags.add(tag));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = widget.details;
    final f = widget.file;
    final names = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _field(l10n.imslpFieldTitle, d.title),
        _field(l10n.imslpFieldComposer, d.composer),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        final narrow = box.maxWidth < 420;
        return ListView(
          children: [
            if (narrow) ...[
              Center(child: ImslpThumb(f.thumbnail, width: 96)),
              const SizedBox(height: 14),
              names,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [
                  ImslpThumb(f.thumbnail, width: 104),
                  Expanded(child: names),
                ],
              ),
            const SizedBox(height: 12),
            Row(
              spacing: 10,
              children: [
                Expanded(child: _field(l10n.imslpFieldKey, d.key)),
                Expanded(child: _field(l10n.imslpFieldPeriod, d.period)),
              ],
            ),
            const SizedBox(height: 12),
            _label(l10n.imslpFieldTags),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final t in d.tags) _chip(t),
                SizedBox(width: 150, child: _tagField(l10n)),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ImslpLicenseChip(f),
                Text(
                  [
                    l10n.imslpSource(f.index, f.name),
                    if (f.credit.isNotEmpty) f.credit,
                    if (f.pages != null) l10n.commonPageCount(f.pages!),
                  ].join(' · '),
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ],
            ),
            if (f.restricted) ...[
              const SizedBox(height: 12),
              _warning(l10n.imslpRestrictedWarning(f.mirror)),
            ],
          ],
        );
      },
    );
  }

  Widget _label(String text) =>
      Text(text.toUpperCase(), style: EncoreText.label());

  Widget _field(String label, TextEditingController c) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 5,
    children: [
      _label(label),
      _box(
        TextField(
          controller: c,
          cursorColor: EncoreColors.amber,
          style: EncoreText.sans(size: TextSize.callout),
          decoration: const InputDecoration.collapsed(hintText: null),
        ),
      ),
    ],
  );

  Widget _box(Widget child) => Container(
    height: 38,
    alignment: AlignmentDirectional.centerStart,
    padding: const EdgeInsets.symmetric(horizontal: 11),
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      border: Border.all(color: EncoreColors.border),
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );

  Widget _tagField(AppLocalizations l10n) => Container(
    height: 30,
    alignment: AlignmentDirectional.centerStart,
    padding: const EdgeInsets.symmetric(horizontal: 11),
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      border: Border.all(color: EncoreColors.border),
      borderRadius: BorderRadius.circular(15),
    ),
    child: TextField(
      controller: _tag,
      onSubmitted: _addTag,
      cursorColor: EncoreColors.amber,
      style: EncoreText.sans(size: TextSize.footnote),
      decoration: InputDecoration.collapsed(
        hintText: l10n.imslpAddTag,
        hintStyle: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textMuted,
        ),
      ),
    ),
  );

  Widget _chip(String tag) => Container(
    height: 30,
    padding: const EdgeInsetsDirectional.only(start: 12, end: 2),
    decoration: BoxDecoration(
      color: EncoreColors.fillRaised,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(tag, style: EncoreText.sans(size: TextSize.footnote)),
        Tooltip(
          message: context.l10n.commonRemove,
          child: Tap(
            onTap: () => setState(() => widget.details.tags.remove(tag)),
            radius: 13,
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: AppIcon(
                TablerIcons.x,
                size: 10,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _warning(String text) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: EncoreColors.rose.withValues(alpha: 0.08),
      border: Border.all(color: EncoreColors.rose.withValues(alpha: 0.35)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        const AppIcon(
          TablerIcons.alert_triangle,
          size: 15,
          color: EncoreColors.rose,
        ),
        Expanded(
          child: Text(
            text,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textSecondary,
            ).copyWith(height: 1.45),
          ),
        ),
      ],
    ),
  );
}
