part of 'reader_profile.dart';

const _keys = {
  ReaderAction.autoscroll: LogicalKeyboardKey.f8,
  ReaderAction.nextPiece: LogicalKeyboardKey.f9,
  ReaderAction.previousPiece: LogicalKeyboardKey.f10,
};

Future<void> _prepareFiles() async {
  final dir = await Directory.systemTemp.createTemp('reader-stress');
  await AppStorage.init(dir: dir);
  final bytes = await rootBundle.load(testScoreAsset);
  for (var i = 1; i <= 60; i++) {
    await AppStorage.file('$i.pdf').writeAsBytes(bytes.buffer.asUint8List());
  }
  for (final entry in _keys.entries) {
    InputBindings.shared.bind(entry.key, entry.value);
  }
}

void _action(ScoreViewState view, ReaderAction action) {
  final shortcuts = view.context
      .findAncestorWidgetOfExactType<CallbackShortcuts>()!;
  shortcuts.bindings.entries
      .firstWhere(
        (e) =>
            e.key is SingleActivator &&
            (e.key as SingleActivator).trigger == _keys[action],
      )
      .value();
}

Future<void> _pause(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

Future<void> _swipe(ScoreViewState view, int pointer, int dir) async {
  final box = view.context.findRenderObject()! as RenderBox;
  final size = box.size;
  var pos = box.localToGlobal(
    Offset(size.width * (dir > 0 ? .8 : .2), size.height * .5),
  );
  final delta = Offset(-dir * size.width * .05, 0);
  final send = WidgetsBinding.instance.handlePointerEvent;
  final watch = Stopwatch()..start();
  send(PointerDownEvent(pointer: pointer, position: pos));
  for (var i = 0; i < 12; i++) {
    await _pause(15);
    pos += delta;
    send(
      PointerMoveEvent(
        pointer: pointer,
        position: pos,
        delta: delta,
        timeStamp: watch.elapsed,
      ),
    );
  }
  send(
    PointerUpEvent(pointer: pointer, position: pos, timeStamp: watch.elapsed),
  );
  await _pause(480);
}

Future<void> _stress(
  Library library,
  ScoreViewState initial,
  ScoreViewState? Function() find,
) async {
  final failures = <String>[];
  void check(String name, bool ok) {
    if (!ok) failures.add(name);
    debugPrint(
      'EncoreProfile check=$name ok=$ok slot=${library.activePosition} page=${find()?.widget.page}',
    );
  }

  Future<ScoreViewState> open({
    bool scroll = false,
    bool half = false,
    int slot = 0,
  }) async {
    DisplayModes.resolve(inSetlist: true)
      ..twoUp = false
      ..continuous = scroll
      ..turnBy = half ? TurnBy.half : TurnBy.page
      ..scrollNext = true
      ..pageSeconds = 1
      ..scrollSeconds = 1;
    final clock = Stopwatch()..start();
    replaceReader(
      (find() ?? initial).context,
      library.byId(slot + 1),
      setlist: library.setlistById('profile'),
      setlistSlot: slot,
      instant: true,
      page: 3,
    );
    await _pause(50);
    while ((find()?.widget.page != 3 || library.activePosition != slot + 1) &&
        clock.elapsedMilliseconds < 5000) {
      await _pause(25);
    }
    debugPrint(
      'EncoreProfile open slot=$slot ms=${clock.elapsedMilliseconds} rss=${ProcessInfo.currentRss}',
    );
    await _pause(700);
    return find()!;
  }

  var view = await open();
  check(
    'distinctFiles',
    Library.pathOf(library.byId(1)) != null &&
        Library.pathOf(library.byId(60)) != null,
  );
  for (var i = 0; i < 6; i++) {
    await _swipe(view, 200 + i, i.isEven ? 1 : -1);
    check(
      'swipe$i',
      library.activePosition == (i.isEven ? 2 : 1) &&
          view.widget.page == (i.isEven ? 0 : 3),
    );
  }
  if (const bool.fromEnvironment('ANDROID_SWIPE')) {
    for (var i = 0; i < 4; i++) {
      debugPrint('EncoreProfile androidSwipe=$i');
      final target = i.isEven ? 2 : 1;
      final clock = Stopwatch()..start();
      while (library.activePosition != target &&
          clock.elapsedMilliseconds < 4500) {
        await _pause(50);
      }
      await _pause(350);
      check(
        'android$i',
        library.activePosition == target &&
            view.widget.page == (i.isEven ? 0 : 3),
      );
    }
  }
  for (final d in [1, 1, 1, -1, -1, 1, -1, -1]) {
    view.step(d);
    await _pause(45);
  }
  await _pause(1900);
  check('rapidReverse', library.activePosition == 1 && view.widget.page == 3);
  for (final mode in ['timed', 'half', 'glide']) {
    view = await open(half: mode == 'half', scroll: mode == 'glide');
    _action(view, ReaderAction.autoscroll);
    if (mode == 'half') {
      await _pause(1350);
      check(
        'halfBoundary',
        view.widget.layout.half && library.activePosition == 1,
      );
    }
    final watch = Stopwatch()..start();
    while (library.activePosition == 1 && watch.elapsedMilliseconds < 5000) {
      await _pause(50);
    }
    check(
      mode,
      library.activePosition == 2 &&
          view.widget.scrollMode == (mode == 'glide'),
    );
    await _pause(mode == 'half' ? 2400 : 1600);
    check(
      '${mode}Continues',
      library.activePosition > 2 ||
          (library.activePosition == 2 && view.widget.page >= 1),
    );
    _action(view, ReaderAction.autoscroll);
  }
  view = await open(slot: 2);
  view = await open(slot: 39);
  check('jump40', library.activePosition == 40 && view.widget.page == 3);
  view = await open();
  for (var pass = 0; pass < 4; pass++) {
    final forward = pass.isEven;
    var landed = 0;
    final times = <int>[];
    for (var i = 1; i <= 59; i++) {
      final target = forward ? 1 + i : 60 - i;
      final clock = Stopwatch()..start();
      _action(
        view,
        forward ? ReaderAction.nextPiece : ReaderAction.previousPiece,
      );
      while ((library.activePosition != target || find() == null) &&
          clock.elapsedMilliseconds < 3000) {
        await _pause(20);
      }
      if (library.activePosition != target || find() == null) break;
      view = find()!;
      times.add(clock.elapsedMilliseconds);
      landed++;
      await _pause(210);
    }
    times.sort();
    await _pause(1500);
    debugPrint(
      'EncoreProfile pass=$pass landed=$landed p95ms=${times.isEmpty ? -1 : times[(times.length * .95).ceil() - 1]} rss=${ProcessInfo.currentRss}',
    );
    check('pass$pass', landed == 59);
    if (landed != 59) break;
  }
  debugPrint('EncoreProfile stressDone failures=$failures');
}
