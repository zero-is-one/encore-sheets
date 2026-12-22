import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_picture_cache.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a text stamp is drawn again once its font loads', (
    tester,
  ) async {
    final cache = InkPictureCache();
    addTearDown(cache.dispose);
    var drawn = 0;
    void draw() => cache.pictureOf(
      items: const [
        InkItem(
          kind: InkKind.stamp,
          layer: 0,
          color: Color(0xFF000000),
          width: 20,
          points: [Offset(0.1, 0.1)],
          text: 'text:hand,none:solo',
        ),
      ],
      selected: const {},
      size: const Size(100, 100),
      amount: 0,
      tone: null,
      outlined: false,
      record: (_) => drawn++,
    );
    draw();
    draw();
    expect(drawn, 1);
    await PaintingBinding.instance.handleSystemMessage(<String, dynamic>{
      'type': 'fontsChange',
    });
    draw();
    expect(drawn, 2);
  });
}
