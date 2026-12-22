import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../share/widgets/text_segmented.dart';
import '../ensemble_protocol.dart';
import '../ensemble_session.dart';

/// The remote's score list: only the scores every connected device has.
/// Type to search, or browse by composer, genre or tag; a tap
/// sends every device to that score.
class RemoteScoresSheet extends StatefulWidget {
  const RemoteScoresSheet({super.key});

  static Future<void> open(BuildContext context) async {
    Ensemble.shared.askLibraries();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EncoreColors.ink,
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.85,
        child: RemoteScoresSheet(),
      ),
    );
    Ensemble.shared.doneWithLibraries();
  }

  @override
  State<RemoteScoresSheet> createState() => _RemoteScoresSheetState();
}

class _RemoteScoresSheetState extends State<RemoteScoresSheet> {
  final _query = TextEditingController();
  LibraryFacet _facet = LibraryFacet.title;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  static String _facetLabel(AppLocalizations l10n, LibraryFacet f) =>
      switch (f) {
        LibraryFacet.title => l10n.ensembleFacetTitle,
        LibraryFacet.composer => l10n.ensembleFacetComposer,
        LibraryFacet.genre => l10n.ensembleFacetGenre,
        LibraryFacet.tag => l10n.ensembleFacetTag,
      };

  void _pick(LibraryEntry e) {
    Ensemble.shared.openScore(e);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Text(
              l10n.ensembleRemoteScoresTitle,
              style: EncoreText.serif(size: TextSize.headline),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _query,
              onChanged: (_) => setState(() {}),
              cursorColor: EncoreColors.amber,
              style: EncoreText.sans(size: TextSize.subhead),
              decoration: InputDecoration(
                prefixIcon: const Icon(TablerIcons.search, size: 18),
                hintText: l10n.ensembleRemoteSearchHint,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: TextSegmented(
              options: [
                for (final f in LibraryFacet.values) _facetLabel(l10n, f),
              ],
              selected: _facet.index,
              onSelect: (i) => setState(() => _facet = LibraryFacet.values[i]),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: Ensemble.shared,
              builder: (context, _) => _list(l10n),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(AppLocalizations l10n) {
    final all = Ensemble.shared.sharedLibrary;
    if (all == null) {
      return _note(l10n.ensembleRemoteScoresWaiting, busy: true);
    }
    final found = [
      for (final e in all)
        if (e.matches(_query.text)) e,
    ];
    if (found.isEmpty) return _note(l10n.ensembleRemoteScoresNone);
    if (_facet == LibraryFacet.title) {
      return ListView(children: [for (final e in found) _row(e)]);
    }
    final groups = groupByFacet(found, _facet);
    return ListView(
      children: [
        for (final g in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(g.key.toUpperCase(), style: EncoreText.label()),
          ),
          for (final e in g.value) _row(e),
        ],
      ],
    );
  }

  Widget _row(LibraryEntry e) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    leading: const Icon(TablerIcons.music, size: 20),
    title: Text(e.title, style: EncoreText.sans(size: TextSize.subhead)),
    subtitle: e.composer.isEmpty
        ? null
        : Text(
            e.composer,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
    onTap: () => _pick(e),
  );

  Widget _note(String text, {bool busy = false}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 14,
        children: [
          if (busy) const CircularProgressIndicator(color: EncoreColors.amber),
          Text(
            text,
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.textTertiary,
            ),
          ),
        ],
      ),
    ),
  );
}
