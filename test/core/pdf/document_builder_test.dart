import 'package:encore_sheets/core/pdf/document_builder.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

void main() {
  testWidgets('a PDF that fails to open builds the error, and retries', (
    tester,
  ) async {
    var attempts = 0;
    final ref = PdfDocumentRefByLoader((_) async {
      attempts++;
      throw const FormatException('damaged');
    }, key: PdfDocumentRefKey('broken-test'));
    VoidCallback? retry;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DocumentBuilder(
          documentRef: ref,
          builder: (_, document) => const Text('loading'),
          errorBuilder: (_, error, onRetry) {
            retry = onRetry;
            return Text('error: $error');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('damaged'), findsOneWidget);
    expect(attempts, 1);

    retry!();
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.textContaining('damaged'), findsOneWidget);
  });
}
