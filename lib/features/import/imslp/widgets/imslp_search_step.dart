import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/friendly_error.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../report/problem_messages.dart';
import '../../cloud/widgets/cloud_browser_parts.dart';
import '../../cloud/widgets/cloud_dialog.dart';
import '../imslp_api.dart';
import '../imslp_models.dart';
import 'imslp_parts.dart';

/// The IMSLP popup's first step: a search field, and under it the recent
/// searches and a word about IMSLP (before typing) or the works found.
class ImslpSearchStep extends StatelessWidget {
  const ImslpSearchStep({
    required this.controller,
    required this.results,
    required this.recent,
    required this.onSearch,
    required this.onOpen,
    required this.onRetry,
    super.key,
  });

  final TextEditingController controller;

  /// The search under way or done (null : nothing typed yet).
  final Future<List<ImslpHit>>? results;
  final List<String> recent;

  /// Searches at once (a recent search tapped, or Enter).
  final ValueChanged<String> onSearch;
  final ValueChanged<ImslpHit> onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ImslpSearchField(controller: controller, onSubmit: onSearch),
      const SizedBox(height: 6),
      Expanded(child: _body(context)),
    ],
  );

  Widget _body(BuildContext context) {
    final results = this.results;
    if (results == null) return _home(context);
    return FutureBuilder<List<ImslpHit>>(
      future: results,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const CloudCentered(CloudSpinner());
        }
        if (snap.hasError) {
          return ImslpProblem(error: snap.error!, onRetry: onRetry);
        }
        final hits = snap.data ?? const [];
        if (hits.isEmpty) {
          return CloudCentered(
            CloudMuted(context.l10n.imslpNoMatch(controller.text.trim())),
          );
        }
        return ListView(
          children: [
            CloudSectionHeading(context.l10n.imslpWorks.toUpperCase()),
            for (final h in hits)
              ImslpRow(
                key: ValueKey(h.page),
                leading: ImslpInitials(h.composer),
                title: h.title,
                detail: imslpPersonName(h.composer),
                onTap: () => onOpen(h),
              ),
          ],
        );
      },
    );
  }

  Widget _home(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        if (recent.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(
              l10n.imslpRecent.toUpperCase(),
              style: EncoreText.label(),
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final q in recent)
                Tap(
                  onTap: () => onSearch(q),
                  radius: 15,
                  color: EncoreColors.fillRaised,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        AppIcon(
                          TablerIcons.history,
                          size: 11,
                          color: EncoreColors.textMuted,
                        ),
                        Text(
                          q,
                          style: EncoreText.sans(size: TextSize.footnote),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: EncoreColors.fillFaint,
            border: Border.all(color: EncoreColors.divider),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              const AppIcon(
                TablerIcons.circle_check,
                size: 15,
                color: EncoreColors.emerald,
              ),
              Expanded(
                child: Text(
                  l10n.imslpAbout,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textTertiary,
                  ).copyWith(height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The search box: searches as you type (the popup waits for a pause)
/// and at once on Enter.
class ImslpSearchField extends StatelessWidget {
  const ImslpSearchField({
    required this.controller,
    required this.onSubmit,
    super.key,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      border: Border.all(color: EncoreColors.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      spacing: 8,
      children: [
        AppIcon(TablerIcons.search, size: 15, color: EncoreColors.textMuted),
        Expanded(
          child: TextField(
            controller: controller,
            autofocus: true,
            autocorrect: false,
            textInputAction: TextInputAction.search,
            onSubmitted: onSubmit,
            cursorColor: EncoreColors.amber,
            style: EncoreText.sans(size: TextSize.body),
            decoration: InputDecoration.collapsed(
              hintText: context.l10n.imslpSearchHint,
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

/// Why IMSLP couldn't be read, with a way to try again.
class ImslpProblem extends StatelessWidget {
  const ImslpProblem({required this.error, required this.onRetry, super.key});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final e = error;
    final text = e is ImslpError && !e.offline && e.status != 0
        ? l10n.imslpFailed(e.status)
        : e is ImslpError
        ? l10n.imslpOffline
        : friendlyError(l10n, e);
    return CloudCentered(
      Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          CloudErrorText(text),
          if (isUnexpected(e)) ReportLink('searching IMSLP', e),
          SoftButton(
            label: l10n.commonRetry,
            icon: TablerIcons.refresh,
            height: 36,
            radius: 10,
            fontSize: 13,
            horizontal: 12,
            onTap: onRetry,
          ),
        ],
      ),
    );
  }
}
