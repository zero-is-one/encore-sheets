import 'package:encore_sheets/core/widgets/kept_popover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Counts its builds, starts and reopenings.
class _Probe extends StatefulWidget {
  const _Probe(this.log);

  final List<String> log;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> with ReopenAware {
  @override
  void initState() {
    super.initState();
    widget.log.add('init');
  }

  @override
  void reopened() => widget.log.add('reopened');

  @override
  Widget build(BuildContext context) {
    widget.log.add('build');
    return const SizedBox.square(dimension: 40);
  }
}

void main() {
  testWidgets('kept while hidden, not built again, told when reopened', (
    tester,
  ) async {
    final log = <String>[];
    final probe = _Probe(log);
    Future<void> show({required bool shown, required int opens}) =>
        tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: KeptPopover(
              shown: shown,
              opens: opens,
              // Hidden, the caller hands back the same widget.
              child: shown ? _Probe(log) : probe,
            ),
          ),
        );

    await show(shown: true, opens: 1);
    expect(log, ['init', 'build']);
    expect(find.byType(_Probe), findsOneWidget);

    log.clear();
    await show(shown: false, opens: 1);
    await show(shown: false, opens: 1);
    expect(find.byType(_Probe), findsNothing);
    expect(log, ['build']);

    log.clear();
    await show(shown: true, opens: 2);
    expect(log, ['reopened', 'build']);
    expect(find.byType(_Probe), findsOneWidget);
  });

  testWidgets('fades in when shown, keeping its state at rest', (tester) async {
    final log = <String>[];
    Future<void> show({required bool shown}) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: KeptPopover(shown: shown, opens: 1, child: _Probe(log)),
      ),
    );
    double opacity() => tester
        .widget<Opacity>(
          find.ancestor(
            of: find.byType(_Probe),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;

    await show(shown: true);
    // Its first frame already shows it.
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pump(KeptPopover.enter ~/ 2);
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pump(KeptPopover.enter);
    expect(opacity(), 1);

    // Never made again: the fade doesn't change what wraps it.
    expect(log.where((e) => e == 'init'), hasLength(1));
  });
}
