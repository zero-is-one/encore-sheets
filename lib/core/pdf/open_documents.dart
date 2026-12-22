import 'dart:ui' show VoidCallback;

/// Whatever keeps score PDFs open while it shows, so they can all be closed
/// for a moment: Windows doesn't move a file that's open, and a restore
/// moves every PDF. What's on screen stays as it is meanwhile.
abstract final class OpenDocuments {
  static final _holders = <OpenDocumentHolder>{};

  static void add(OpenDocumentHolder holder) => _holders.add(holder);
  static void remove(OpenDocumentHolder holder) => _holders.remove(holder);

  /// Closes the PDFs open now, and returns what opens them again (for
  /// those still showing). What shows a PDF after this opens it as ever.
  static VoidCallback close() {
    final closed = [..._holders];
    for (final h in closed) {
      h.closeDocuments();
    }
    return () {
      for (final h in closed.where(_holders.contains)) {
        h.reopenDocuments();
      }
    };
  }
}

abstract interface class OpenDocumentHolder {
  /// Lets go of the PDFs, opening none until [reopenDocuments].
  void closeDocuments();
  void reopenDocuments();
}
