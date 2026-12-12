import 'dart:async';
import 'dart:io';

import 'package:encore_sheets/core/l10n/friendly_error.dart';
import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/features/import/job/import_report.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  test('file, network, format and permission errors read plainly', () {
    expect(
      friendlyError(_en, const PathNotFoundException('a.pdf', OSError())),
      _en.errorFileMissing,
    );
    expect(
      friendlyError(_en, const SocketException('Failed host lookup')),
      _en.errorOffline,
    );
    expect(friendlyError(_en, TimeoutException('slow')), _en.errorOffline);
    expect(
      friendlyError(_en, const FormatException('bad')),
      _en.errorBadFormat,
    );
    expect(
      friendlyError(_en, PlatformException(code: 'camera_access_denied')),
      _en.errorPermissionOff,
    );
    expect(friendlyError(_en, StateError('x')), _en.errorUnknown);
  });

  test('technical details drop the exception name', () {
    expect(technicalError(const FormatException('bad byte')), 'bad byte');
  });

  test('only errors and unreadable files are tried again', () {
    final unit = ImportUnit(ImportKind.pdf, [XFile('a.pdf')]);
    final report = ImportReport([
      ImportOutcome('a', problem: ImportProblem.failed, unit: unit),
      ImportOutcome('b', problem: ImportProblem.unreadable, unit: unit),
      ImportOutcome('c', problem: ImportProblem.duplicate, unit: unit),
      ImportOutcome('d', unit: unit),
    ]);
    expect([for (final o in report.retryable) o.name], ['a', 'b']);
  });
}
