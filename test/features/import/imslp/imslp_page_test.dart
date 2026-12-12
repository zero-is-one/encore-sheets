import 'dart:convert';

import 'package:encore_sheets/features/import/imslp/imslp_api.dart';
import 'package:encore_sheets/features/import/imslp/imslp_models.dart';
import 'package:encore_sheets/features/import/imslp/imslp_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'imslp_fixture.dart';

void main() {
  group('work page', () {
    final work = parseImslpWork(
      'Little Suite, Op.7 (Doe, Jane)',
      imslpWorkHtml,
    );

    test('reads the General Information table', () {
      expect(work.title, 'Little Suite');
      expect(work.composer, 'Doe, Jane');
      expect(work.catalogue, 'Op.7');
      expect(work.year, '1888');
      expect(work.style, 'Romantic');
      expect(work.instrumentation, 'violin, cello');
      // No Key row: the movements share one.
      expect(work.key, 'B-flat minor');
      expect(work.fullTitle, 'Little Suite, Op.7');
      expect(work.seeAlso, isEmpty);
    });

    test('lists the PDFs of the three tabs, nothing else', () {
      expect(work.files.map((f) => f.index), [1001, 1002, 1003, 1004, 1005]);
      expect(work.filesOf(ImslpFileKind.score).length, 2);
      expect(work.filesOf(ImslpFileKind.parts).map((f) => f.name), [
        'Violin',
        'Cello',
      ]);
      expect(work.filesOf(ImslpFileKind.arrangement).single.index, 1005);
    });

    test('reads a file and its edition', () {
      final f = work.files.first;
      expect(f.name, 'Complete Score');
      expect(f.section, 'Complete');
      expect(f.editor, 'First edition');
      expect(f.publisher, 'Leipzig: Somebody & Sons, 1890. Plate 12.');
      expect(f.pages, 13);
      expect(f.size, '1.87MB');
      expect(f.downloads, 4521);
      expect(f.copyright, 'Public Domain');
      expect(f.license, ImslpLicense.publicDomain);
      expect(f.restricted, isFalse);
      expect(
        f.thumbnail.toString(),
        'https://imslp.org/images/thumb/a/a0/TN-Doe.jpg/400px-TN-Doe.jpg',
      );
    });

    test('marks files kept on a mirror and Creative Commons parts', () {
      final modern = work.files[1];
      expect(modern.mirror, 'EU');
      expect(modern.restricted, isTrue);
      expect(modern.credit, 'A. Modern (1950–2020)');
      final parts = work.filesOf(ImslpFileKind.parts);
      // Files of one edition share its table.
      expect(
        parts.every((p) => p.license == ImslpLicense.creativeCommons),
        true,
      );
      expect(parts.first.size, '120KB');
    });

    test('an arrangement keeps its headings, arranger and accidentals', () {
      final f = work.filesOf(ImslpFileKind.arrangement).single;
      expect(f.name, 'No.2 in B♭ minor');
      expect(f.section, 'Selections · For Guitar (Strummer)');
      expect(f.arranger, 'Sam Strummer');
      expect(f.credit, 'Sam Strummer');
    });
  });

  test('a pointer page lists the works it names', () {
    final w = parseImslpWork('Song (Doe, Jane)', imslpPointerHtml);
    expect(w.files, isEmpty);
    expect(w.seeAlso.map((h) => h.page), [
      'Song Cycle, Op.3 (Doe, Jane)',
      'Evening Song (Doe, Jane)',
    ]);
  });

  test('titles, names and keys', () {
    const hit = ImslpHit('Nocturnes, Op.9 (Chopin, Frédéric)');
    expect(hit.title, 'Nocturnes, Op.9');
    expect(hit.composer, 'Chopin, Frédéric');
    expect(imslpPersonName(hit.composer), 'Frédéric Chopin');
    expect(const ImslpHit('Anonymous Song').composer, '');
    expect(imslpKey('B-flat minor'), (note: 'B♭', minor: true));
    expect(imslpKey('F-sharp major'), (note: 'F♯', minor: false));
    expect(imslpKey('C major'), (note: 'C', minor: false));
    expect(imslpKey('Various'), isNull);
  });

  group('search', () {
    test('keeps the ranking and follows redirects, each work once', () {
      final hits = parseImslpSearch({
        'query': {
          'redirects': [
            {
              'from': 'Old Name (Doe, Jane)',
              'to': 'Little Suite, Op.7 (Doe, Jane)',
            },
          ],
          'search': [
            {'title': 'Old Name (Doe, Jane)'},
            {'title': 'Evening Song (Doe, Jane)'},
            {'title': 'Little Suite, Op.7 (Doe, Jane)'},
          ],
        },
      });
      expect(hits.map((h) => h.page), [
        'Little Suite, Op.7 (Doe, Jane)',
        'Evening Song (Doe, Jane)',
      ]);
    });

    test('asks the wiki API and names the app', () async {
      late http.Request sent;
      final api = HttpImslpApi(
        client: MockClient((r) async {
          sent = r;
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'query': {
                  'search': [
                    {'title': 'Évocation (Doe, Jane)'},
                  ],
                },
              }),
            ),
            200,
          );
        }),
      );
      final hits = await api.search('evocation');
      expect(hits.single.title, 'Évocation');
      expect(sent.url.host, 'imslp.org');
      expect(sent.url.queryParameters['srsearch'], 'evocation');
      expect(sent.headers['User-Agent'], HttpImslpApi.userAgent);
    });

    test('reports server errors and no connection', () async {
      final failing = HttpImslpApi(
        client: MockClient((_) async => http.Response('', 503)),
      );
      await expectLater(
        failing.search('x'),
        throwsA(isA<ImslpError>().having((e) => e.status, 'status', 503)),
      );
      final offline = HttpImslpApi(
        client: MockClient((_) async => throw http.ClientException('down')),
      );
      await expectLater(
        offline.search('x'),
        throwsA(isA<ImslpError>().having((e) => e.offline, 'offline', true)),
      );
    });
  });
}
