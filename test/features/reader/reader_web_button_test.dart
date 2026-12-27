import 'dart:async';

import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/localized_app.dart';

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

/// A page that never finishes drawing.
class _Page extends Fake implements PdfPage {
  @override
  double get width => 600;
  @override
  double get height => 800;
  @override
  bool get isLoaded => true;
  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      switch (invocation.memberName) {
        #render => Completer<PdfImage?>().future,
        #loadLinks => Future<List<PdfLink>>.value(const []),
        _ => super.noSuchMethod(invocation),
      };
}

final _document = _Document();

class _Document extends Fake implements PdfDocument {
  @override
  final List<PdfPage> pages = [for (var i = 0; i < 10; i++) _Page()];
  @override
  Stream<PdfDocumentEvent> get events => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

void main() {
  testWidgets("a web button says so when its address won't open", (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    Library.shared = Library.sample();
    ReaderTabs.shared.reset();
    final score = sampleScores[0];
    void keepOpen() {}
    final document = scoreDocumentRef(score).resolveListenable()
      ..addListener(keepOpen)
      ..setDocument(_document);
    addTearDown(() => document.removeListener(keepOpen));
    // Not pumpAndSettle: the reader can keep a frame scheduled.
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Object? Function() launch = () => false;
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    messenger.setMockMethodCallHandler(channel, (_) async => launch());
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(LocalizedApp(home: ReaderScreen(score: score)));
    await settle();
    ScoreMarks.of(score.id).buttons
      ..clear()
      ..add(
        PageButton(
          page: 0,
          at: const Offset(0.5, 0.5),
          label: 'Site',
          action: ButtonAction.website,
          value: 'example.com/notes',
        ),
      );
    addTearDown(() => ScoreMarks.forget(score.id));
    final hub = MidiHub.shared;
    final press = (bytes: [0xB0, 22, 127], device: 'Pedal');
    hub.bind(ReaderAction.nextButton, MidiMessage.fromBytes(press.bytes));
    addTearDown(() => hub.bindings[ReaderAction.nextButton] = []);
    Future<void> tap() async {
      hub
        ..receive(press)
        ..receive((bytes: [0xB0, 22, 0], device: 'Pedal'));
      await settle();
    }

    final said = find.textContaining('open https://example.com/notes');
    for (final fails in <Object? Function()>[
      () => false,
      () => throw PlatformException(code: 'ACTIVITY_NOT_FOUND'),
    ]) {
      launch = fails;
      await tap();
      expect(said, findsOneWidget);
      await tester.pump(const Duration(seconds: 20));
      await settle();
      expect(said, findsNothing);
    }
    launch = () => true;
    await tap();
    expect(said, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
