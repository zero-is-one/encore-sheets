import '../../../../core/l10n/l10n.dart';
import '../../marks/songbook_index.dart';

extension IndexFieldLabel on IndexField {
  String label(AppLocalizations l10n) => switch (this) {
    IndexField.title => l10n.detailsFieldTitle,
    IndexField.start => l10n.indexImportFieldStart,
    IndexField.end => l10n.indexImportFieldEnd,
    IndexField.pages => l10n.indexImportFieldPages,
    IndexField.composer => l10n.browseFieldComposer,
    IndexField.genre => l10n.browseFilterGenre,
    IndexField.key => l10n.detailsFieldKey,
    IndexField.tags => l10n.detailsFieldTags,
    IndexField.skip => l10n.indexImportFieldSkip,
  };
}

extension SheetRowMessage on SheetRow {
  /// Why the row can't be imported, or what happens to its end page; null
  /// when there's nothing to say. [pageCount] is how many pages the PDF has.
  String? message(AppLocalizations l10n, int pageCount) => switch (problem) {
    IndexProblem.noTitle => l10n.indexImportNoTitle,
    IndexProblem.noPage => l10n.indexImportNoPage,
    IndexProblem.beforeFirst => l10n.indexImportBeforeFirst(start!),
    IndexProblem.pastLast => l10n.indexImportPastLast(start!, pageCount),
    null => switch (note) {
      IndexNote.endPastLast => l10n.indexImportEndPastLast(end!, pageCount),
      IndexNote.endBeforeStart => l10n.indexImportEndBeforeStart(end!),
      null => null,
    },
  };
}
