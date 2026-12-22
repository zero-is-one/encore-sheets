import 'dart:convert';

/// The text in a text file's [bytes]: UTF-16 when the file starts with its
/// byte order mark (Excel's "Unicode Text"), else UTF-8, else Windows-1252,
/// which older programs save. A UTF-8 file with a damaged character or two
/// is still UTF-8.
String decodeTextFile(List<int> bytes) {
  if (bytes.length >= 2) {
    final little = bytes[0] == 0xFF && bytes[1] == 0xFE;
    if (little || (bytes[0] == 0xFE && bytes[1] == 0xFF)) {
      return String.fromCharCodes([
        for (var i = 2; i + 1 < bytes.length; i += 2)
          little ? bytes[i] | bytes[i + 1] << 8 : bytes[i] << 8 | bytes[i + 1],
      ]);
    }
  }
  try {
    return utf8.decode(bytes);
  } on FormatException {
    final text = utf8.decode(bytes, allowMalformed: true);
    final units = text.codeUnits;
    final damaged = units.where((u) => u == 0xFFFD).length;
    if (units.where((u) => u >= 0x80).length > 2 * damaged) return text;
    return String.fromCharCodes([
      for (final b in bytes) b >= 0x80 && b < 0xA0 ? _windows1252[b - 0x80] : b,
    ]);
  }
}

/// Windows-1252's characters 0x80 to 0x9F; the rest are Latin-1's. The
/// five it leaves undefined keep their own code.
const _windows1252 = [
  0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, //
  0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F,
  0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
  0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178,
];
