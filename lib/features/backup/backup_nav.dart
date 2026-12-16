import 'dart:io';

import 'package:material_ui/material_ui.dart' show Widget;

import '../../core/l10n/l10n.dart';
import 'places/copy_groups.dart';

/// A page of the Backup card: its title, and what it shows.
typedef BackupStep = ({String Function(AppLocalizations) title, Widget page});

/// What the pages of the Backup card ask of it.
abstract interface class BackupNav {
  /// Opens a page over this one; the card's arrow comes back.
  void push(BackupStep step);

  /// Goes back one page.
  void pop();

  /// Goes to the first page.
  void home();

  /// Closes the card.
  void close();

  /// Shows a short note.
  void toast(String message);

  /// While true nothing closes the card: the library is being replaced.
  set busy(bool value);

  /// The library was replaced: reads it again, and opens it.
  Future<void> reload();

  /// Opens Sync › Merge from a backup with [file] chosen.
  void merge(File file, String label);

  /// The backups in each place.
  CopyFinder get finder;

  /// How big the library, and the recordings in it, are; null until
  /// measured.
  int? get libraryBytes;
  int? get audioBytes;
}
