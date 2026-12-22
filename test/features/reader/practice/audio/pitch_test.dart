import 'package:encore_sheets/features/reader/practice/audio/pitch.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('notes read as typed, sharps and flats too', () {
    expect(midiOfNote('A4'), 69);
    expect(midiOfNote('a4'), 69);
    expect(midiOfNote('F#3'), 54);
    expect(midiOfNote('F♯3'), 54);
    expect(midiOfNote('Bb4'), 70);
    expect(midiOfNote('B♭4'), 70);
    expect(midiOfNote('bb4'), 70);
    expect(midiOfNote('b4'), 71);
    expect(midiOfNote('H4'), isNull);
    expect(midiOfNote(''), isNull);
  });
}
